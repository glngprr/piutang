import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/controllers/dashboard_controller.dart';
import 'package:piutang/controllers/payment_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/debts/debt_detail_view.dart';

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

class _FakeAuth implements AuthService {
  _FakeAuth(this._user);
  final StreamController<User?> _ctrl = StreamController<User?>.broadcast();
  User? _user;
  @override
  Stream<User?> get authStateChanges => _ctrl.stream;
  @override
  User? get currentUser => _user;
  @override
  Future<bool> hasActiveSession() async => _user != null;
  @override
  Future<void> logout() async {
    _user = null;
    _ctrl.add(null);
  }

  Future<void> dispose() => _ctrl.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDriver implements LocalNotificationDriver {
  final List<Map<String, dynamic>> shown = <Map<String, dynamic>>[];
  final Map<int, Map<String, dynamic>> scheduled = <int, Map<String, dynamic>>{};

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);
  @override
  Future<void> cancelAll() async => scheduled.clear();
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
  }) async {
    scheduled[id] = {'title': title, 'body': body, 'payload': payload};
  }

  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    shown.add({'id': id, 'title': title, 'body': body, 'payload': payload});
  }
}

class _MemDb implements LocalDatabaseDataSource {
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
  Future<List<Map<String, dynamic>>> getCustomers(String uid, {required bool isArchived}) async =>
      customers.values
          .where((r) => r['user_id'] == uid && r['is_archived'] == (isArchived ? 1 : 0))
          .map(Map<String, dynamic>.from)
          .toList();
  @override
  Future<Map<String, dynamic>?> getDebtById(String id) async => debts[id];
  @override
  Future<List<Map<String, dynamic>>> getDebts(String uid, {required bool isArchived}) async =>
      debts.values
          .where((r) => r['user_id'] == uid && r['is_archived'] == (isArchived ? 1 : 0))
          .map(Map<String, dynamic>.from)
          .toList();
  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String uid, String cid) async =>
      debts.values
          .where((r) => r['user_id'] == uid && r['customer_id'] == cid)
          .map(Map<String, dynamic>.from)
          .toList();
  @override
  Future<Map<String, dynamic>?> getPaymentById(String id) async => payments[id];
  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String uid, String did) async =>
      payments.values
          .where((r) => r['user_id'] == uid && r['debt_id'] == did)
          .map(Map<String, dynamic>.from)
          .toList();
  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String uid) async =>
      customers.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).toList();
  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String uid) async =>
      debts.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).toList();
  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String uid) async =>
      payments.values.where((r) => r['user_id'] == uid && r['sync_status'] != SyncStatus.synced).toList();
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
  @override
  Future<void> saveDebtAndPayment(Map<String, dynamic> debtRow, Map<String, dynamic> paymentRow) async {
    debts[debtRow['id'] as String] = Map<String, dynamic>.from(debtRow);
    payments[paymentRow['id'] as String] = Map<String, dynamic>.from(paymentRow);
  }
  @override
  Future<void> rollbackPaymentAndRestoreDebt({
    required String paymentId,
    required String debtId,
    Map<String, dynamic>? previousDebtRow,
  }) async {
    payments.remove(paymentId);
    if (previousDebtRow != null) {
      debts[debtId] = Map<String, dynamic>.from(previousDebtRow);
    } else {
      debts.remove(debtId);
    }
  }
  @override
  Future<int> getPendingPaymentsSumForDebt(String debtId) async {
    int sum = 0;
    for (final row in payments.values) {
      if (row['debt_id'] == debtId && row['sync_status'] != SyncStatus.synced) {
        sum += row['amount'] as int;
      }
    }
    return sum;
  }
}

class _MemRemote implements CustomerDataSource, DebtDataSource, PaymentDataSource {
  final Map<String, Map<String, dynamic>> customers = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments = <String, Map<String, dynamic>>{};
  final List<String> syncOrder = <String>[];
  Completer<void>? remoteGate;
  bool isOffline = false;

  Future<void> _guard() async {
    final gate = remoteGate;
    if (gate != null) {
      await gate.future;
    }
    if (isOffline) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }

  @override
  Future<void> archiveCustomer(String id) async {
    await _guard();
    customers[id]?['is_archived'] = true;
  }
  @override
  Future<void> archiveDebt(String id) async {
    await _guard();
    debts[id]?['is_archived'] = true;
  }
  @override
  Future<void> createCustomer(String id, Map<String, dynamic> data) async {
    await _guard();
    syncOrder.add('customer:$id');
    customers[id] = Map<String, dynamic>.from(data);
  }
  @override
  Future<void> createDebt(String id, Map<String, dynamic> data) async {
    await _guard();
    syncOrder.add('debt:$id');
    debts[id] = Map<String, dynamic>.from(data);
  }
  @override
  Future<void> createPaymentAndUpdateDebt({
    required String paymentId,
    required Map<String, dynamic> paymentData,
    required String debtId,
    required int newPaidAmount,
  }) async {
    await _guard();
    syncOrder.add('payment:$paymentId');
    payments[paymentId] = Map<String, dynamic>.from(paymentData);
    if (debts.containsKey(debtId)) debts[debtId] = {...debts[debtId]!, 'paid_amount': newPaidAmount};
  }
  @override
  Future<void> deleteCustomer(String id) async => customers.remove(id);
  @override
  Future<void> deleteDebt(String id) async => debts.remove(id);
  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String uid) async {
    await _guard();
    return customers.values.where((d) => d['user_id'] == uid && d['is_archived'] == false).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String uid) async {
    await _guard();
    return debts.values.where((d) => d['user_id'] == uid && d['is_archived'] == false).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String uid) async {
    await _guard();
    return payments.values.where((p) => p['user_id'] == uid).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String uid) async =>
      customers.values.where((d) => d['user_id'] == uid && d['is_archived'] == true).map(Map<String, dynamic>.from).toList();
  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String uid) async =>
      debts.values.where((d) => d['user_id'] == uid && d['is_archived'] == true).map(Map<String, dynamic>.from).toList();
  @override
  Future<Map<String, dynamic>?> getCustomerById(String id) async => customers[id];
  @override
  Future<Map<String, dynamic>?> getDebtById(String id) async {
    await _guard();
    return debts[id];
  }
  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String uid, String cid) async =>
      debts.values.where((d) => d['user_id'] == uid && d['customer_id'] == cid).map(Map<String, dynamic>.from).toList();
  @override
  Future<Map<String, dynamic>?> getPaymentById(String id) async {
    await _guard();
    return payments[id];
  }
  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String uid, String did) async {
    await _guard();
    return payments.values.where((p) => p['user_id'] == uid && p['debt_id'] == did).map(Map<String, dynamic>.from).toList();
  }
  @override
  Future<void> restoreCustomer(String id) async => customers[id]?['is_archived'] = false;
  @override
  Future<void> restoreDebt(String id) async => debts[id]?['is_archived'] = false;
  @override
  Future<void> updateCustomer(String id, Map<String, dynamic> data) async => customers[id] = {...customers[id]!, ...data};
  @override
  Future<void> updateDebt(String id, Map<String, dynamic> data) async => debts[id] = {...debts[id]!, ...data};
}

void main() {
  group('Dashboard, Pembayaran Cicilan & Uji Notifikasi UI', () {
    late _FakeAuth fakeAuth;
    late _FakeDriver fakeDriver;
    late _MemDb localDb;
    late _MemRemote remote;
    late DatabaseService dbService;
    late FirestoreService firestoreService;
    late NotificationService notificationService;
    late CustomerRepository customerRepo;
    late DebtRepository debtRepo;
    late PaymentRepository paymentRepo;
    int seq = 0;

    setUp(() {
      Get.testMode = false;
      seq = 0;
      fakeAuth = _FakeAuth(_FakeUser(uid: 'owner-1', displayName: 'Warung Berkah', email: 'berkah@warung.id'));
      fakeDriver = _FakeDriver();
      localDb = _MemDb();
      remote = _MemRemote();
      dbService = DatabaseService(dataSource: localDb);
      firestoreService = FirestoreService(
        dataSource: remote,
        debtDataSource: remote,
        paymentDataSource: remote,
        currentUidProvider: () => fakeAuth.currentUser?.uid,
        idGenerator: () => 'rec-${++seq}',
      );
      notificationService = NotificationService(driver: fakeDriver);
      customerRepo = CustomerRepository(
        databaseService: dbService,
        firestoreService: firestoreService,
      );
      debtRepo = DebtRepository(
        databaseService: dbService,
        firestoreService: firestoreService,
        customerRepository: customerRepo,
      );
      paymentRepo = PaymentRepository(
        databaseService: dbService,
        firestoreService: firestoreService,
        debtRepository: debtRepo,
      );

      Get.put<AuthService>(fakeAuth, permanent: true);
      Get.put<DatabaseService>(dbService, permanent: true);
      Get.put<FirestoreService>(firestoreService, permanent: true);
      Get.put<NotificationService>(notificationService, permanent: true);
      Get.put<CustomerRepository>(customerRepo, permanent: true);
      Get.put<DebtRepository>(debtRepo, permanent: true);
      Get.put<PaymentRepository>(paymentRepo, permanent: true);
      Get.put<AuthController>(AuthController(fakeAuth), permanent: true);
    });

    tearDown(() async {
      Get.reset();
      await fakeAuth.dispose();
    });

    test('validasi PaymentController menolak nominal <= 0, melebihi sisa utang, dan transaksi lunas', () {
      expect(
        PaymentController.validatePaymentAmount('', remainingAmount: 50000, isPaidOff: false),
        isNotNull,
      );
      expect(
        PaymentController.validatePaymentAmount('0', remainingAmount: 50000, isPaidOff: false),
        isNotNull,
      );
      expect(
        PaymentController.validatePaymentAmount('60000', remainingAmount: 50000, isPaidOff: false),
        contains('melebihi sisa utang'),
      );
      expect(
        PaymentController.validatePaymentAmount('50000', remainingAmount: 50000, isPaidOff: false),
        isNull,
      );
      expect(
        PaymentController.validatePaymentAmount('10000', remainingAmount: 0, isPaidOff: true),
        contains('sudah lunas'),
      );
    });

    testWidgets(
      'alur Dashboard -> Uji Notifikasi -> Detail Utang -> Catat Cicilan -> Bayar Lunas',
      (tester) async {
        final cust = await customerRepo.createCustomer(
          name: 'Bu Siti',
          phone: '08123456789',
        );
        final today = DateTime.now();
        await debtRepo.createDebt(
          customerId: cust.id,
          description: 'Sembako Mingguan',
          totalAmount: 150000,
          transactionDate: today.subtract(const Duration(days: 5)),
          dueDate: today.subtract(const Duration(days: 1)), // terlambat
        );

        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.home,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Dashboard menampilkan ringkasan piutang & jumlah pelanggan berutang
        expect(find.byType(HomeView), findsOneWidget);
        expect(find.text('Halo, Warung Berkah'), findsOneWidget);
        expect(find.text('Rp150.000'), findsOneWidget);
        expect(find.text('1 Pelanggan'), findsOneWidget);
        expect(fakeDriver.scheduled.length, 1);

        // Scroll ke bagian Pengingat Jatuh Tempo
        await tester.scrollUntilVisible(
          find.text('Pengingat Jatuh Tempo'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Jatuh Tempo'), findsOneWidget);

        // 2. Uji notifikasi jatuh tempo dari Dashboard
        final testNotifBtn = find.text('Uji Notifikasi');
        await tester.ensureVisible(testNotifBtn);
        await tester.pumpAndSettle();
        await tester.tap(testNotifBtn);
        await tester.pumpAndSettle();
        expect(fakeDriver.shown.length, 1);
        expect(fakeDriver.shown.first['title'], contains('Bu Siti'));

        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // 3. Ketuk utang mendesak di Dashboard untuk membuka DebtDetailView
        await tester.scrollUntilVisible(
          find.text('Bu Siti'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bu Siti'));
        await tester.pumpAndSettle();

        expect(find.byType(DebtDetailView), findsOneWidget);
        expect(find.text('Belum ada pembayaran cicilan untuk transaksi ini.'), findsOneWidget);

        // 4. Catat pembayaran cicilan pertama: validasi melebihi sisa -> lalu Rp50.000
        await tester.tap(find.text('Catat Pembayaran'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField), '200000');
        await tester.tap(find.text('Simpan Pembayaran'));
        await tester.pump();
        expect(find.textContaining('melebihi sisa utang'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField), '50000');
        await tester.tap(find.text('Simpan Pembayaran'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Sisa utang menjadi Rp100.000 dan riwayat cicilan #1 tampil
        expect(find.text('Rp100.000'), findsOneWidget);
        expect(find.text('Rp50.000'), findsOneWidget);
        expect(find.text('1 cicilan'), findsOneWidget);

        // 5. Pelunasan memakai tombol cepat "Bayar Lunas"
        await tester.tap(find.text('Catat Pembayaran'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bayar Lunas'));
        await tester.pump();
        await tester.tap(find.text('Simpan Pembayaran'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Status menjadi Lunas, sisa Rp0, tombol dinonaktifkan, pengingat dibatalkan (BR-10)
        expect(find.text('Rp0'), findsOneWidget);
        expect(find.text('Transaksi Sudah Lunas'), findsOneWidget);
        expect(find.text('2 cicilan'), findsOneWidget);
        expect(fakeDriver.scheduled, isEmpty);
      },
    );

    test(
        'DashboardController memuat data SQLite lebih dulu saat Firestore lambat/offline lalu menyinkronkan customers -> debts -> payments berurutan',
        () async {
      remote.isOffline = true;
      final cust = await customerRepo.createCustomer(name: 'Pak Budi');
      final debt = await debtRepo.createDebt(
        customerId: cust.id,
        description: 'Beras 10kg',
        totalAmount: 100000,
        transactionDate: DateTime(2026, 12, 1),
        dueDate: DateTime(2026, 12, 25),
      );
      await paymentRepo.recordPayment(
        debt: debt,
        amount: 10000,
        paymentDate: DateTime(2026, 12, 5),
      );
      expect(await paymentRepo.getPendingSyncCount(), 3);

      // Saat Firestore menggantung di gate, loadDashboard() tetap langsung selesai
      // dan menampilkan data SQLite.
      remote.isOffline = false;
      final gate = Completer<void>();
      remote.remoteGate = gate;

      final dashboard = DashboardController(
        debtRepository: debtRepo,
        customerRepository: customerRepo,
        paymentRepository: paymentRepo,
        notificationService: notificationService,
      );

      await dashboard.loadDashboard();

      expect(dashboard.isLoading.value, isFalse);
      expect(dashboard.customers.length, 1);
      expect(dashboard.debts.length, 1);
      expect(dashboard.totalRemainingReceivables, 90000);
      expect(dashboard.errorMessage.value, isNull);

      // Lepaskan gate jaringan -> sinkronisasi latar belakang menyelesaikan antrean
      // dengan urutan customers -> debts -> payments tanpa duplikasi.
      gate.complete();
      remote.remoteGate = null;
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(dashboard.isSyncing.value, isFalse);
      expect(dashboard.pendingSyncCount.value, 0);
      expect(remote.syncOrder, <String>[
        'customer:${cust.id}',
        'debt:${debt.id}',
        'payment:rec-3',
      ]);
      expect(remote.payments.length, 1);
      expect(remote.debts[debt.id]?['paid_amount'], 10000);

      // Sync ulang tidak menduplikasi pembayaran.
      final resync = await dashboard.syncNow();
      expect(resync.syncedCount, 0);
      expect(remote.payments.length, 1);
      expect(remote.debts[debt.id]?['paid_amount'], 10000);
    });
  });
}
