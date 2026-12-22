import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';
import 'package:piutang/views/customers/archived_customer_list_view.dart';
import 'package:piutang/views/customers/customer_form_view.dart';
import 'package:piutang/views/customers/customer_list_view.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/debts/debt_detail_view.dart';
import 'package:piutang/views/debts/debt_form_view.dart';
import 'package:piutang/views/debts/debt_list_view.dart';
import 'package:piutang/views/profile/profile_view.dart';
import 'package:piutang/views/widgets/piutang_bottom_nav.dart';

class _FakeUser implements User {
  _FakeUser({required this.uid, this.displayName, this.email});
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
  _FakeAuthService(this._user);
  final StreamController<User?> _ctrl = StreamController<User?>.broadcast();
  final User? _user;
  @override
  Stream<User?> get authStateChanges => _ctrl.stream;
  @override
  User? get currentUser => _user;
  @override
  Future<bool> hasActiveSession() async => _user != null;
  Future<void> dispose() => _ctrl.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDriver implements LocalNotificationDriver {
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> initialize({void Function(String? payload)? onTap}) async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    String? payload,
  }) async {}
  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {}
}

class _MemLocalDb implements LocalDatabaseDataSource {
  final Map<String, Map<String, dynamic>> customers = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments = <String, Map<String, dynamic>>{};

  @override
  Future<void> deleteCustomerRow(String id) async => customers.remove(id);
  @override
  Future<void> deleteDebtRow(String id) async => debts.remove(id);
  @override
  Future<void> deletePaymentRow(String id) async => payments.remove(id);
  @override
  Future<List<Map<String, dynamic>>> getAllCustomers(String uid) async =>
      customers.values.where((r) => r['user_id'] == uid).map(Map<String, dynamic>.from).toList();
  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String uid) async =>
      payments.values.where((r) => r['user_id'] == uid).map(Map<String, dynamic>.from).toList();
  @override
  Future<Map<String, dynamic>?> getCustomerById(String id) async => customers[id];
  @override
  Future<List<Map<String, dynamic>>> getCustomers(String uid, {required bool isArchived}) async {
    final target = isArchived ? 1 : 0;
    return customers.values.where((r) => r['user_id'] == uid && r['is_archived'] == target).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<Map<String, dynamic>?> getDebtById(String id) async => debts[id];
  @override
  Future<List<Map<String, dynamic>>> getDebts(String uid, {required bool isArchived}) async {
    final target = isArchived ? 1 : 0;
    return debts.values.where((r) => r['user_id'] == uid && r['is_archived'] == target).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String uid, String cid) async =>
      debts.values.where((r) => r['user_id'] == uid && r['customer_id'] == cid).map(Map<String, dynamic>.from).toList();
  @override
  Future<Map<String, dynamic>?> getPaymentById(String id) async => payments[id];
  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String uid, String did) async =>
      payments.values.where((r) => r['user_id'] == uid && r['debt_id'] == did).map(Map<String, dynamic>.from).toList();
  @override
  Future<int> getPendingPaymentsSumForDebt(String debtId) async => 0;
  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String uid) async =>
      customers.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).map(Map<String, dynamic>.from).toList();
  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String uid) async =>
      debts.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).map(Map<String, dynamic>.from).toList();
  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String uid) async =>
      payments.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).map(Map<String, dynamic>.from).toList();
  @override
  Future<void> replaceSyncedCustomers(String uid, List<Map<String, dynamic>> rows, {required bool isArchived}) async {
    for (final r in rows) {
      customers[r['id'] as String] = Map<String, dynamic>.from(r);
    }
  }
  @override
  Future<void> replaceSyncedDebts(String uid, List<Map<String, dynamic>> rows, {required bool isArchived}) async {
    for (final r in rows) {
      debts[r['id'] as String] = Map<String, dynamic>.from(r);
    }
  }
  @override
  Future<void> replaceSyncedPaymentsByDebt(String uid, String did, List<Map<String, dynamic>> rows) async {
    for (final r in rows) {
      payments[r['id'] as String] = Map<String, dynamic>.from(r);
    }
  }
  @override
  Future<void> rollbackPaymentAndRestoreDebt({required String paymentId, required String debtId, Map<String, dynamic>? previousDebtRow}) async {}
  @override
  Future<void> saveDebtAndPayment(Map<String, dynamic> debtRow, Map<String, dynamic> paymentRow) async {}
  @override
  Future<void> updateCustomerSyncStatus(String id, String s) async => customers[id]?['sync_status'] = s;
  @override
  Future<void> updateDebtSyncStatus(String id, String s) async => debts[id]?['sync_status'] = s;
  @override
  Future<void> updatePaymentSyncStatus(String id, String s) async => payments[id]?['sync_status'] = s;
  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async => customers[row['id'] as String] = Map<String, dynamic>.from(row);
  @override
  Future<void> upsertDebt(Map<String, dynamic> row) async => debts[row['id'] as String] = Map<String, dynamic>.from(row);
  @override
  Future<void> upsertPayment(Map<String, dynamic> row) async => payments[row['id'] as String] = Map<String, dynamic>.from(row);
}

class _MemRemote implements CustomerDataSource, DebtDataSource, PaymentDataSource {
  @override
  Future<void> archiveCustomer(String id) async {}
  @override
  Future<void> archiveDebt(String id) async {}
  @override
  Future<void> createCustomer(String id, Map<String, dynamic> data) async {}
  @override
  Future<void> createDebt(String id, Map<String, dynamic> data) async {}
  @override
  Future<void> createPaymentAndUpdateDebt({required String paymentId, required Map<String, dynamic> paymentData, required String debtId, required int newPaidAmount}) async {}
  @override
  Future<void> deleteCustomer(String id) async {}
  @override
  Future<void> deleteDebt(String id) async {}
  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String uid) async => <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String uid) async => <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String uid) async => <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String uid) async => <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String uid) async => <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>?> getCustomerById(String id) async => null;
  @override
  Future<Map<String, dynamic>?> getDebtById(String id) async => null;
  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String uid, String cid) async => <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>?> getPaymentById(String id) async => null;
  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String uid, String did) async => <Map<String, dynamic>>[];
  @override
  Future<void> restoreCustomer(String id) async {}
  @override
  Future<void> restoreDebt(String id) async {}
  @override
  Future<void> updateCustomer(String id, Map<String, dynamic> data) async {}
  @override
  Future<void> updateDebt(String id, Map<String, dynamic> data) async {}
}

void main() {
  group('Persistent Bottom Navigation', () {
    late _FakeAuthService fakeAuth;
    late _MemLocalDb localDb;
    late _MemRemote remote;

    setUp(() {
      Get.testMode = false;
      fakeAuth = _FakeAuthService(_FakeUser(uid: 'owner-1', displayName: 'Warung', email: 'w@warung.id'));
      localDb = _MemLocalDb();
      remote = _MemRemote();
      final dbService = DatabaseService(dataSource: localDb);
      final firestoreService = FirestoreService(
        dataSource: remote,
        debtDataSource: remote,
        paymentDataSource: remote,
        currentUidProvider: () => 'owner-1',
        idGenerator: () => 'id-1',
      );
      final customerRepo = CustomerRepository(databaseService: dbService, firestoreService: firestoreService);
      final debtRepo = DebtRepository(databaseService: dbService, firestoreService: firestoreService, customerRepository: customerRepo);
      final paymentRepo = PaymentRepository(databaseService: dbService, firestoreService: firestoreService, debtRepository: debtRepo);

      Get.put<AuthService>(fakeAuth, permanent: true);
      Get.put<DatabaseService>(dbService, permanent: true);
      Get.put<FirestoreService>(firestoreService, permanent: true);
      Get.put<NotificationService>(NotificationService(driver: _FakeDriver()), permanent: true);
      Get.put<CustomerRepository>(customerRepo, permanent: true);
      Get.put<DebtRepository>(debtRepo, permanent: true);
      Get.put<PaymentRepository>(paymentRepo, permanent: true);
      Get.put<AuthController>(AuthController(fakeAuth), permanent: true);
    });

    tearDown(() async {
      Get.reset();
      await fakeAuth.dispose();
    });

    testWidgets(
      'bottom navigation tampil konsisten pada Dashboard, Pelanggan, Utang, dan Profil serta perpindahan tab berfungsi',
      (tester) async {
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.home,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Dashboard (index 0)
        expect(find.byType(HomeView), findsOneWidget);
        expect(find.byType(PiutangBottomNav), findsOneWidget);
        expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);

        // 2. Tab Pelanggan (index 1)
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Pelanggan')));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerListView), findsOneWidget);
        expect(find.byType(PiutangBottomNav), findsOneWidget);
        expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);

        // 3. Tab Utang (index 2)
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Utang')));
        await tester.pumpAndSettle();
        expect(find.byType(DebtListView), findsOneWidget);
        expect(find.byType(PiutangBottomNav), findsOneWidget);
        expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);

        // 4. Tab Profil (index 3)
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profil')));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileView), findsOneWidget);
        expect(find.byType(PiutangBottomNav), findsOneWidget);
        expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);

        // 5. Kembali ke Tab Dashboard (index 0)
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Dashboard')));
        await tester.pumpAndSettle();
        expect(find.byType(HomeView), findsOneWidget);
        expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
      },
    );

    testWidgets(
      'halaman sekunder (form, arsip, detail utang) tidak menampilkan bottom navigation',
      (tester) async {
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.customers,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();

        // Form Tambah Pelanggan tidak menampilkan NavigationBar
        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerFormView), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);

        await tester.pageBack();
        await tester.pumpAndSettle();

        // Arsip Pelanggan tidak menampilkan NavigationBar
        await tester.tap(find.byTooltip('Arsip Pelanggan'));
        await tester.pumpAndSettle();
        expect(find.byType(ArchivedCustomerListView), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);

        // Pindah ke Utang -> Form Utang & Detail Utang tidak menampilkan NavigationBar
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Utang')));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        expect(find.byType(DebtFormView), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);

        // Detail Utang
        Get.toNamed(
          Routes.debtDetail,
          arguments: DebtModel(
            id: 'd-1',
            userId: 'owner-1',
            customerId: 'c-1',
            description: 'Tes',
            totalAmount: 50000,
            paidAmount: 0,
            transactionDate: DateTime(2026, 12, 1),
            dueDate: DateTime(2026, 12, 20),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DebtDetailView), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
      },
    );
  });
}
