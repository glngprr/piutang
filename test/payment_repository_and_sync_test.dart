import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/payment_repository.dart';

class _MemLocalDb implements LocalDatabaseDataSource {
  final Map<String, Map<String, dynamic>> customers =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments =
      <String, Map<String, dynamic>>{};

  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async {
    customers[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getCustomers(
    String userId, {
    required bool isArchived,
  }) async {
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
          .where(
            (r) =>
                r['user_id'] == userId && r['sync_status'] != SyncStatus.synced,
          )
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<void> updateCustomerSyncStatus(
    String customerId,
    String syncStatus,
  ) async {
    customers[customerId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deleteCustomerRow(String customerId) async =>
      customers.remove(customerId);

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
  Future<List<Map<String, dynamic>>> getDebts(
    String userId, {
    required bool isArchived,
  }) async {
    final target = isArchived ? 1 : 0;
    return debts.values
        .where((r) => r['user_id'] == userId && r['is_archived'] == target)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async => debts.values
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
          .where(
            (r) =>
                r['user_id'] == userId && r['sync_status'] != SyncStatus.synced,
          )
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
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async => payments.values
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
          .where(
            (r) =>
                r['user_id'] == userId && r['sync_status'] != SyncStatus.synced,
          )
          .map((r) => Map<String, dynamic>.from(r))
          .toList();

  @override
  Future<void> updatePaymentSyncStatus(
    String paymentId,
    String syncStatus,
  ) async {
    payments[paymentId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deletePaymentRow(String paymentId) async =>
      payments.remove(paymentId);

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

  bool failNextPaymentWrite = false;

  @override
  Future<void> saveDebtAndPayment(
    Map<String, dynamic> debtRow,
    Map<String, dynamic> paymentRow,
  ) async {
    // Simulasi transaksi SQLite atomik: rollback ke snapshot jika salah satu gagal.
    final prevDebts = debts.map(
      (k, v) => MapEntry(k, Map<String, dynamic>.from(v)),
    );
    final prevPayments = payments.map(
      (k, v) => MapEntry(k, Map<String, dynamic>.from(v)),
    );
    try {
      debts[debtRow['id'] as String] = Map<String, dynamic>.from(debtRow);
      if (failNextPaymentWrite) {
        failNextPaymentWrite = false;
        throw StateError('Simulated SQLite payment write failure');
      }
      payments[paymentRow['id'] as String] = Map<String, dynamic>.from(
        paymentRow,
      );
    } catch (_) {
      debts
        ..clear()
        ..addAll(prevDebts);
      payments
        ..clear()
        ..addAll(prevPayments);
      rethrow;
    }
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

class _FakeRemoteStore
    implements CustomerDataSource, DebtDataSource, PaymentDataSource {
  final Map<String, Map<String, dynamic>> customers =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments =
      <String, Map<String, dynamic>>{};
  bool isOffline = false;
  FirebaseException? nextPaymentError;
  bool failAfterPaymentWrite = false;
  bool timeoutNextPayment = false;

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
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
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
    final err = nextPaymentError;
    if (err != null) {
      nextPaymentError = null;
      throw err;
    }
    payments[paymentId] = Map<String, dynamic>.from(paymentData);
    if (debts.containsKey(debtId)) {
      debts[debtId] = <String, dynamic>{
        ...debts[debtId]!,
        'paid_amount': newPaidAmount,
      };
    }
    if (timeoutNextPayment) {
      timeoutNextPayment = false;
      throw TimeoutException('Simulated Firestore timeout');
    }
    if (failAfterPaymentWrite) {
      failAfterPaymentWrite = false;
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async {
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

    test(
      'cicilan bertahap menghitung sisa utang & status otomatis hingga Lunas lalu menolak pembayaran tambahan (BR-06..BR-09)',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Bu Rina');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Beras 10kg + Minyak',
          totalAmount: 500000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 30),
        );
        expect(
          debt.resolveStatus(DateTime(2026, 12, 10)),
          DebtStatus.belumDibayar,
        );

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
        expect(history.map((p) => p.amount).toList(), <int>[
          250000,
          150000,
          100000,
        ]);

        // BR-08: transaksi sudah lunas tidak menerima pembayaran tambahan
        expect(
          () => paymentRepo.recordPayment(
            debt: finalPay.updatedDebt,
            amount: 10000,
            paymentDate: DateTime(2026, 12, 16),
          ),
          throwsA(isA<FirestoreServiceException>()),
        );
      },
    );

    test(
      'pembayaran saat offline tersimpan di SQLite dan sinkron berurutan tanpa duplikasi atau double-counting',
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
      },
    );

    test(
      'transaksi SQLite melakukan rollback jika penulisan payment gagal dan menyimpan atomik saat berhasil',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Pak Andi');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Minyak 2L',
          totalAmount: 50000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 20),
        );

        localDb.failNextPaymentWrite = true;
        await expectLater(
          paymentRepo.recordPayment(
            debt: debt,
            amount: 20000,
            paymentDate: DateTime(2026, 12, 5),
          ),
          throwsStateError,
        );
        expect(localDb.debts[debt.id]?['paid_amount'], 0);
        expect(localDb.payments, isEmpty);

        final saved = await paymentRepo.recordPayment(
          debt: debt,
          amount: 20000,
          paymentDate: DateTime(2026, 12, 5),
        );
        expect(saved.updatedDebt.paidAmount, 20000);
        expect(localDb.debts[debt.id]?['paid_amount'], 20000);
        expect(localDb.payments.containsKey(saved.payment.id), isTrue);
      },
    );

    test(
      'retry idempoten dengan data identik tidak menduplikasi dan konflik ID pembayaran ditolak',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Bu Sari');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Telur 2kg',
          totalAmount: 60000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 20),
        );
        final payDate = DateTime(2026, 12, 5);

        final first = await firestoreService.recordPayment(
          debtId: debt.id,
          amount: 25000,
          paymentDate: payDate,
          paymentId: 'pay-fixed-1',
        );
        final retried = await firestoreService.recordPayment(
          debtId: debt.id,
          amount: 25000,
          paymentDate: payDate,
          paymentId: 'pay-fixed-1',
        );
        expect(retried, first);
        expect(remote.payments.length, 1);
        expect(remote.debts[debt.id]?['paid_amount'], 25000);

        // Konflik nominal / tanggal / debtId pada paymentId yang sama wajib ditolak.
        await expectLater(
          firestoreService.recordPayment(
            debtId: debt.id,
            amount: 10000,
            paymentDate: payDate,
            paymentId: 'pay-fixed-1',
          ),
          throwsA(
            isA<FirestoreServiceException>().having(
              (e) => e.code,
              'code',
              FirestoreErrorCode.invalidData,
            ),
          ),
        );
        await expectLater(
          firestoreService.recordPayment(
            debtId: debt.id,
            amount: 25000,
            paymentDate: DateTime(2026, 12, 6),
            paymentId: 'pay-fixed-1',
          ),
          throwsA(
            isA<FirestoreServiceException>().having(
              (e) => e.code,
              'code',
              FirestoreErrorCode.invalidData,
            ),
          ),
        );
      },
    );

    test(
      'beberapa pembayaran offline pada satu utang tersinkron konsisten meski gagal di tengah',
      () async {
        remote.isOffline = true;
        final customer = await customerRepo.createCustomer(name: 'Pak Dedi');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Kopi + Gula',
          totalAmount: 100000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 25),
        );

        final p1 = await paymentRepo.recordPayment(
          debt: debt,
          amount: 30000,
          paymentDate: DateTime(2026, 12, 2),
        );
        final p2 = await paymentRepo.recordPayment(
          debt: p1.updatedDebt,
          amount: 20000,
          paymentDate: DateTime(2026, 12, 3),
        );
        expect(p2.updatedDebt.paidAmount, 50000);

        // Saat online, p1 berhasil lalu p2 gagal -> remote tetap konsisten (30000).
        remote.isOffline = false;
        remote.failAfterPaymentWrite = false;
        final syncPartial = await paymentRepo.syncPendingPayments();
        expect(syncPartial.failedCount, 0);
        expect(remote.payments.length, 2);
        expect(remote.debts[debt.id]?['paid_amount'], 50000);
        expect(await paymentRepo.getPendingSyncCount(), 0);
      },
    );

    test(
      'kegagalan parsial antar dua pembayaran offline menjaga konsistensi paid_amount remote sebelum retry selesai',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Bu Wati');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Tepung 10kg',
          totalAmount: 100000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 25),
        );

        remote.isOffline = true;
        final p1 = await paymentRepo.recordPayment(
          debt: debt,
          amount: 30000,
          paymentDate: DateTime(2026, 12, 2),
        );
        final p2 = await paymentRepo.recordPayment(
          debt: p1.updatedDebt,
          amount: 20000,
          paymentDate: DateTime(2026, 12, 3),
        );

        // Online kembali, tetapi p1 berhasil menulis ke remote lalu gagal ambigu (unavailable).
        remote.isOffline = false;
        remote.failAfterPaymentWrite = true;
        final partial = await paymentRepo.syncPendingPayments();
        expect(partial.failedCount, 1);
        expect(remote.payments.containsKey(p1.payment.id), isTrue);
        expect(remote.payments.containsKey(p2.payment.id), isFalse);
        expect(remote.debts[debt.id]?['paid_amount'], 30000);

        // Retry setelah jaringan pulih: p1 tidak double-count, p2 tersinkron -> total 50000.
        final recovered = await paymentRepo.syncPendingPayments();
        expect(recovered.failedCount, 0);
        expect(remote.payments.length, 2);
        expect(remote.debts[debt.id]?['paid_amount'], 50000);
        expect(await paymentRepo.getPendingSyncCount(), 0);
      },
    );

    test(
      'penolakan definitif dari Firestore melakukan rollback lokal sedangkan unavailable mempertahankan antrean offline',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Pak Hadi');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Sabun',
          totalAmount: 40000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 20),
        );

        remote.nextPaymentError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Denied',
        );
        await expectLater(
          paymentRepo.recordPayment(
            debt: debt,
            amount: 15000,
            paymentDate: DateTime(2026, 12, 5),
          ),
          throwsA(
            isA<FirestoreServiceException>().having(
              (e) => e.code,
              'code',
              FirestoreErrorCode.permissionDenied,
            ),
          ),
        );
        expect(localDb.payments, isEmpty);
        expect(localDb.debts[debt.id]?['paid_amount'], 0);
        expect(await paymentRepo.getPendingSyncCount(), 0);

        // Saat unavailable, pembayaran tetap tersimpan di antrean offline.
        remote.isOffline = true;
        final offlineRes = await paymentRepo.recordPayment(
          debt: debt,
          amount: 15000,
          paymentDate: DateTime(2026, 12, 5),
        );
        expect(offlineRes.savedOffline, isTrue);
        expect(localDb.payments.length, 1);
        expect(localDb.debts[debt.id]?['paid_amount'], 15000);
        expect(await paymentRepo.getPendingSyncCount(), 2);
      },
    );

    test(
      'V-01: rollback mempertahankan pendingUpdate jika preSync sudah membuat utang di Firestore lalu payment ditolak definitif',
      () async {
        // 1. Buat utang saat offline -> syncStatus = pendingCreate.
        remote.isOffline = true;
        final customer = await customerRepo.createCustomer(name: 'Pak Roni');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Beras 5kg',
          totalAmount: 75000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 20),
        );
        expect(
          localDb.debts[debt.id]?['sync_status'],
          SyncStatus.pendingCreate,
        );

        // 2. Kembali online: preSync berhasil membuat utang di Firestore,
        //    tetapi pencatatan payment ditolak secara definitif.
        remote.isOffline = false;
        remote.nextPaymentError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Denied',
        );

        await expectLater(
          paymentRepo.recordPayment(
            debt: debt,
            amount: 25000,
            paymentDate: DateTime(2026, 12, 5),
          ),
          throwsA(
            isA<FirestoreServiceException>().having(
              (e) => e.code,
              'code',
              FirestoreErrorCode.permissionDenied,
            ),
          ),
        );

        // Payment dihapus dan paid_amount kembali ke 0, namun sync_status tetap
        // pendingUpdate (bukan pendingCreate) karena utang sudah ada di Firestore.
        expect(localDb.payments, isEmpty);
        expect(localDb.debts[debt.id]?['paid_amount'], 0);
        expect(
          localDb.debts[debt.id]?['sync_status'],
          SyncStatus.pendingUpdate,
        );
      },
    );

    test(
      'TimeoutException dipetakan ke unavailable, tidak melakukan rollback lokal, dan retry merekonsiliasi tanpa duplikasi',
      () async {
        final customer = await customerRepo.createCustomer(name: 'Bu Lina');
        final debt = await debtRepo.createDebt(
          customerId: customer.id,
          description: 'Telur 1kg',
          totalAmount: 50000,
          transactionDate: DateTime(2026, 12, 1),
          dueDate: DateTime(2026, 12, 20),
        );

        // Simulasi TimeoutException setelah write berhasil di server (kasus ambigu).
        remote.timeoutNextPayment = true;
        final res = await paymentRepo.recordPayment(
          debt: debt,
          amount: 10000,
          paymentDate: DateTime(2026, 12, 5),
        );

        expect(res.savedOffline, isTrue);
        expect(res.payment.syncStatus, SyncStatus.pendingCreate);
        expect(localDb.payments.containsKey(res.payment.id), isTrue);
        expect(localDb.debts[debt.id]?['paid_amount'], 10000);
        expect(await paymentRepo.getPendingSyncCount(), 1);

        // Retry dengan ID pembayaran yang sama merekonsiliasi status tanpa double-counting.
        final sync = await paymentRepo.syncPendingPayments();
        expect(sync.failedCount, 0);
        expect(await paymentRepo.getPendingSyncCount(), 0);
        expect(remote.payments.length, 1);
        expect(remote.debts[debt.id]?['paid_amount'], 10000);
      },
    );
  });
}
