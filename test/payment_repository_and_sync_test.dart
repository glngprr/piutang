import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/payment_repository.dart';

class _MemLocalDb implements LocalDatabaseDataSource {
  final Map<String, Map<String, dynamic>> customers = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments = <String, Map<String, dynamic>>{};

  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async {
    customers[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getCustomers(String userId, {required bool isArchived}) async {
    final target = isArchived ? 1 : 0;
    return customers.values
        .where((r) => r['user_id'] == userId && r['is_archived'] == target)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getAllCustomers(String userId) async =>
      customers.values
          .where((r) => r['user_id'] == userId)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final r = customers[customerId];
    return r == null ? null : Map<String, dynamic>.from(r);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String userId) async =>
      customers.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<void> updateCustomerSyncStatus(String customerId, String syncStatus) async {
    customers[customerId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deleteCustomerRow(String customerId) async => customers.remove(customerId);

  @override
  Future<void> replaceSyncedCustomers(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    for (final row in remoteRows) {
      customers[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<void> upsertDebt(Map<String, dynamic> row) async {
    debts[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getDebts(String userId, {required bool isArchived}) async {
    final target = isArchived ? 1 : 0;
    return debts.values
        .where((r) => r['user_id'] == userId && r['is_archived'] == target)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String userId, String customerId) async =>
      debts.values
          .where((r) => r['user_id'] == userId && r['customer_id'] == customerId)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async {
    final r = debts[debtId];
    return r == null ? null : Map<String, dynamic>.from(r);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String userId) async =>
      debts.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<void> updateDebtSyncStatus(String debtId, String syncStatus) async {
    debts[debtId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deleteDebtRow(String debtId) async => debts.remove(debtId);

  @override
  Future<void> replaceSyncedDebts(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    for (final row in remoteRows) {
      debts[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<void> upsertPayment(Map<String, dynamic> row) async {
    payments[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String userId, String debtId) async =>
      payments.values
          .where((r) => r['user_id'] == userId && r['debt_id'] == debtId)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async =>
      payments.values
          .where((r) => r['user_id'] == userId)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    final r = payments[paymentId];
    return r == null ? null : Map<String, dynamic>.from(r);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String userId) async =>
      payments.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<void> updatePaymentSyncStatus(String paymentId, String syncStatus) async {
    payments[paymentId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deletePaymentRow(String paymentId) async => payments.remove(paymentId);

  @override
  Future<void> replaceSyncedPaymentsByDebt(
    String userId,
    String debtId,
    List<Map<String, dynamic>> remoteRows,
  ) async {
    final pendingIds = payments.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['debt_id'] == debtId &&
              r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => r['id'] as String)
        .toSet();
    payments.removeWhere(
      (_, r) =>
          r['user_id'] == userId &&
          r['debt_id'] == debtId &&
          r['sync_status'] == SyncStatus.synced,
    );
    for (final row in remoteRows) {
      final id = row['id'] as String;
      if (!pendingIds.contains(id)) {
        payments[id] = Map<String, dynamic>.from(row);
      }
    }
  }
}

class _FakeRemoteStore
    implements CustomerDataSource, DebtDataSource, PaymentDataSource {
  final Map<String, Map<String, dynamic>> customers = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments = <String, Map<String, dynamic>>{};
  bool isOffline = false;

  void _check() {
    if (isOffline) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }

  @override
  Future<void> createCustomer(String id, Map<String, dynamic> data) async {
    _check();
    customers[id] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    _check();
    return customers.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == false)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    _check();
    return customers.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == true)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String id) async {
    _check();
    final d = customers[id];
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  @override
  Future<void> updateCustomer(String id, Map<String, dynamic> data) async {
    _check();
    if (customers.containsKey(id)) customers[id] = {...customers[id]!, ...data};
  }

  @override
  Future<void> archiveCustomer(String id) async {
    _check();
    customers[id]?['is_archived'] = true;
  }

  @override
  Future<void> restoreCustomer(String id) async {
    _check();
    customers[id]?['is_archived'] = false;
  }

  @override
  Future<void> deleteCustomer(String id) async {
    _check();
    customers.remove(id);
  }

  @override
  Future<void> createDebt(String id, Map<String, dynamic> data) async {
    _check();
    debts[id] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String userId) async {
    _check();
    return debts.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == false)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String userId) async {
    _check();
    return debts.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == true)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(String userId, String customerId) async {
    _check();
    return debts.values
        .where((d) => d['user_id'] == userId && d['customer_id'] == customerId)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String id) async {
    _check();
    final d = debts[id];
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  @override
  Future<void> updateDebt(String id, Map<String, dynamic> data) async {
    _check();
    if (debts.containsKey(id)) debts[id] = {...debts[id]!, ...data};
  }

  @override
  Future<void> archiveDebt(String id) async {
    _check();
    debts[id]?['is_archived'] = true;
  }

  @override
  Future<void> restoreDebt(String id) async {
    _check();
    debts[id]?['is_archived'] = false;
  }

  @override
  Future<void> deleteDebt(String id) async {
    _check();
    debts.remove(id);
  }

  @override
  Future<void> createPaymentAndUpdateDebt({
    required String paymentId,
    required Map<String, dynamic> paymentData,
    required String debtId,
    required int newPaidAmount,
  }) async {
    _check();
    payments[paymentId] = Map<String, dynamic>.from(paymentData);
    if (debts.containsKey(debtId)) {
      debts[debtId] = <String, dynamic>{
        ...debts[debtId]!,
        'paid_amount': newPaidAmount,
      };
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(String userId, String debtId) async {
    _check();
    return payments.values
        .where((p) => p['user_id'] == userId && p['debt_id'] == debtId)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async {
    _check();
    return payments.values
        .where((p) => p['user_id'] == userId)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    _check();
    final p = payments[paymentId];
    return p == null ? null : Map<String, dynamic>.from(p);
  }
}

void main() {
  group('PaymentRepository (BR-06, BR-07, BR-08, BR-09 & Offline Sync)', () {
    late _MemLocalDb localDb;
    late _FakeRemoteStore remote;
    late DatabaseService dbService;
    late FirestoreService firestoreService;
    late CustomerRepository customerRepo;
    late DebtRepository debtRepo;
    late PaymentRepository paymentRepo;
    int seq = 0;

    setUp(() {
      seq = 0;
      localDb = _MemLocalDb();
      remote = _FakeRemoteStore();
      dbService = DatabaseService(dataSource: localDb);
      firestoreService = FirestoreService(
        dataSource: remote,
        debtDataSource: remote,
        paymentDataSource: remote,
        currentUidProvider: () => 'owner-1',
        idGenerator: () => 'id-${++seq}',
      );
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
    });

    test('cicilan bertahap menghitung sisa utang & status otomatis hingga Lunas lalu menolak pembayaran tambahan (BR-06..BR-09)',
        () async {
      final customer = await customerRepo.createCustomer(name: 'Bu Rina');
      final debt = await debtRepo.createDebt(
        customerId: customer.id,
        description: 'Beras 10kg + Minyak',
        totalAmount: 500000,
        transactionDate: DateTime(2026, 12, 1),
        dueDate: DateTime(2026, 12, 30),
      );
      expect(debt.resolveStatus(DateTime(2026, 12, 10)), DebtStatus.belumDibayar);

      // BR-06: tolak nominal <= 0
      expect(
        () => paymentRepo.recordPayment(
          debt: debt,
          amount: 0,
          paymentDate: DateTime(2026, 12, 5),
        ),
        throwsA(isA<FirestoreServiceException>()),
      );

      // BR-07: tolak nominal > sisa utang
      expect(
        () => paymentRepo.recordPayment(
          debt: debt,
          amount: 550000,
          paymentDate: DateTime(2026, 12, 5),
        ),
        throwsA(isA<FirestoreServiceException>()),
      );

      // Cicilan 1: Rp100.000
      final first = await paymentRepo.recordPayment(
        debt: debt,
        amount: 100000,
        paymentDate: DateTime(2026, 12, 5),
      );
      expect(first.updatedDebt.paidAmount, 100000);
      expect(first.updatedDebt.remainingAmount, 400000);
      expect(
        first.updatedDebt.resolveStatus(DateTime(2026, 12, 10)),
        DebtStatus.belumLunas,
      );

      // Cicilan 2: Rp150.000 -> sisa Rp250.000
      final second = await paymentRepo.recordPayment(
        debt: first.updatedDebt,
        amount: 150000,
        paymentDate: DateTime(2026, 12, 10),
      );
      expect(second.updatedDebt.paidAmount, 250000);
      expect(second.updatedDebt.remainingAmount, 250000);

      // Cicilan 3 (Pelunasan): Rp250.000 -> sisa Rp0 (Lunas)
      final finalPay = await paymentRepo.recordPayment(
        debt: second.updatedDebt,
        amount: 250000,
        paymentDate: DateTime(2026, 12, 15),
      );
      expect(finalPay.updatedDebt.remainingAmount, 0);
      expect(finalPay.updatedDebt.isPaidOff, isTrue);
      expect(finalPay.updatedDebt.resolveStatus(), DebtStatus.lunas);
      expect(remote.debts[debt.id]?['paid_amount'], 500000);

      // BR-09: setiap pembayaran tersimpan sebagai riwayat tersendiri
      final history = await paymentRepo.getPaymentsByDebt(debt.id);
      expect(history.length, 3);
      expect(history.map((p) => p.amount).toList(), <int>[250000, 150000, 100000]);

      // BR-08: transaksi sudah lunas tidak menerima pembayaran tambahan
      expect(
        () => paymentRepo.recordPayment(
          debt: finalPay.updatedDebt,
          amount: 10000,
          paymentDate: DateTime(2026, 12, 16),
        ),
        throwsA(isA<FirestoreServiceException>()),
      );
    });

    test('pembayaran saat offline tersimpan di SQLite dan sinkron berurutan tanpa duplikasi atau double-counting',
        () async {
      remote.isOffline = true;

      final customer = await customerRepo.createCustomer(name: 'Pak Joko');
      final debt = await debtRepo.createDebt(
        customerId: customer.id,
        description: 'Gula Pasir 5kg',
        totalAmount: 100000,
        transactionDate: DateTime(2026, 12, 15),
        dueDate: DateTime(2026, 12, 25),
      );

      final pay1 = await paymentRepo.recordPayment(
        debt: debt,
        amount: 40000,
        paymentDate: DateTime(2026, 12, 18),
      );
      expect(pay1.savedOffline, isTrue);
      expect(pay1.payment.syncStatus, SyncStatus.pendingCreate);
      expect(pay1.updatedDebt.paidAmount, 40000);
      expect(remote.payments, isEmpty);
      expect(await paymentRepo.getPendingSyncCount(), 3);

      // Kembali online -> sinkronisasi berurutan customers -> debts -> payments
      remote.isOffline = false;
      final sync1 = await paymentRepo.syncPendingPayments();
      expect(sync1.failedCount, 0);
      expect(sync1.syncedCount, 3);
      expect(await paymentRepo.getPendingSyncCount(), 0);
      expect(remote.customers.containsKey(customer.id), isTrue);
      expect(remote.debts[debt.id]?['paid_amount'], 40000);
      expect(remote.payments.containsKey(pay1.payment.id), isTrue);

      // Sinkronisasi ulang bersifat idempoten (tidak duplikasi / double count)
      final sync2 = await paymentRepo.syncPendingPayments();
      expect(sync2.syncedCount, 0);
      expect(remote.payments.length, 1);
      expect(remote.debts[debt.id]?['paid_amount'], 40000);
    });
  });
}
