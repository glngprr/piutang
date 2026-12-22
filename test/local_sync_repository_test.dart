import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';

class _InMemoryLocalDatabaseDataSource implements LocalDatabaseDataSource {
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
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['is_archived'] == target &&
              r['sync_status'] != SyncStatus.pendingDelete,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getAllCustomers(String userId) async {
    return customers.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['sync_status'] != SyncStatus.pendingDelete,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final row = customers[customerId];
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String userId) async {
    return customers.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<void> updateCustomerSyncStatus(
    String customerId,
    String syncStatus,
  ) async {
    final existing = customers[customerId];
    if (existing != null) {
      existing['sync_status'] = syncStatus;
    }
  }

  @override
  Future<void> deleteCustomerRow(String customerId) async {
    customers.remove(customerId);
  }

  @override
  Future<void> replaceSyncedCustomers(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    final target = isArchived ? 1 : 0;
    final pendingIds = customers.values
        .where(
          (r) =>
              r['user_id'] == userId && r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => r['id'] as String)
        .toSet();

    customers.removeWhere(
      (_, r) =>
          r['user_id'] == userId &&
          r['is_archived'] == target &&
          r['sync_status'] == SyncStatus.synced,
    );
    for (final row in remoteRows) {
      final id = row['id'] as String;
      if (!pendingIds.contains(id)) {
        customers[id] = Map<String, dynamic>.from(row);
      }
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
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['is_archived'] == target &&
              r['sync_status'] != SyncStatus.pendingDelete,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
    return debts.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['customer_id'] == customerId &&
              r['is_archived'] == 0 &&
              r['sync_status'] != SyncStatus.pendingDelete,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async {
    final row = debts[debtId];
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String userId) async {
    return debts.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<void> updateDebtSyncStatus(String debtId, String syncStatus) async {
    final existing = debts[debtId];
    if (existing != null) {
      existing['sync_status'] = syncStatus;
    }
  }

  @override
  Future<void> deleteDebtRow(String debtId) async {
    debts.remove(debtId);
  }

  @override
  Future<void> replaceSyncedDebts(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    final target = isArchived ? 1 : 0;
    final pendingIds = debts.values
        .where(
          (r) =>
              r['user_id'] == userId && r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => r['id'] as String)
        .toSet();

    debts.removeWhere(
      (_, r) =>
          r['user_id'] == userId &&
          r['is_archived'] == target &&
          r['sync_status'] == SyncStatus.synced,
    );
    for (final row in remoteRows) {
      final id = row['id'] as String;
      if (!pendingIds.contains(id)) {
        debts[id] = Map<String, dynamic>.from(row);
      }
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
  ) async {
    return payments.values
        .where((r) => r['user_id'] == userId && r['debt_id'] == debtId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async {
    return payments.values
        .where((r) => r['user_id'] == userId)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    final row = payments[paymentId];
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String userId) async {
    return payments.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['sync_status'] != SyncStatus.synced,
        )
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<void> updatePaymentSyncStatus(
    String paymentId,
    String syncStatus,
  ) async {
    final existing = payments[paymentId];
    if (existing != null) {
      existing['sync_status'] = syncStatus;
    }
  }

  @override
  Future<void> deletePaymentRow(String paymentId) async {
    payments.remove(paymentId);
  }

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

  @override
  Future<void> saveDebtAndPayment(
    Map<String, dynamic> debtRow,
    Map<String, dynamic> paymentRow,
  ) async {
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

class _FakeRemoteCustomers implements CustomerDataSource {
  final Map<String, Map<String, dynamic>> storage =
      <String, Map<String, dynamic>>{};
  bool isOffline = false;
  int createCalls = 0;

  void _checkNetwork() {
    if (isOffline) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }

  @override
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _checkNetwork();
    createCalls++;
    storage[customerId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    _checkNetwork();
    return storage.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == false)
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    _checkNetwork();
    return storage.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == true)
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    _checkNetwork();
    final d = storage[customerId];
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  @override
  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _checkNetwork();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, ...data};
  }

  @override
  Future<void> archiveCustomer(String customerId) async {
    _checkNetwork();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': true};
  }

  @override
  Future<void> restoreCustomer(String customerId) async {
    _checkNetwork();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': false};
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    _checkNetwork();
    storage.remove(customerId);
  }
}

class _FakeRemoteDebts implements DebtDataSource {
  final Map<String, Map<String, dynamic>> storage =
      <String, Map<String, dynamic>>{};
  bool isOffline = false;
  int createCalls = 0;

  void _checkNetwork() {
    if (isOffline) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }

  @override
  Future<void> createDebt(String debtId, Map<String, dynamic> data) async {
    _checkNetwork();
    createCalls++;
    storage[debtId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String userId) async {
    _checkNetwork();
    return storage.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == false)
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String userId) async {
    _checkNetwork();
    return storage.values
        .where((d) => d['user_id'] == userId && d['is_archived'] == true)
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
    _checkNetwork();
    return storage.values
        .where(
          (d) =>
              d['user_id'] == userId &&
              d['customer_id'] == customerId &&
              d['is_archived'] == false,
        )
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async {
    _checkNetwork();
    final d = storage[debtId];
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  @override
  Future<void> updateDebt(String debtId, Map<String, dynamic> data) async {
    _checkNetwork();
    final existing = storage[debtId];
    if (existing == null) return;
    storage[debtId] = <String, dynamic>{...existing, ...data};
  }

  @override
  Future<void> archiveDebt(String debtId) async {
    _checkNetwork();
    final existing = storage[debtId];
    if (existing == null) return;
    storage[debtId] = <String, dynamic>{...existing, 'is_archived': true};
  }

  @override
  Future<void> restoreDebt(String debtId) async {
    _checkNetwork();
    final existing = storage[debtId];
    if (existing == null) return;
    storage[debtId] = <String, dynamic>{...existing, 'is_archived': false};
  }

  @override
  Future<void> deleteDebt(String debtId) async {
    _checkNetwork();
    storage.remove(debtId);
  }
}

void main() {
  group('Offline Storage & Sync (SQLite + Firestore Repository)', () {
    late _InMemoryLocalDatabaseDataSource localDataSource;
    late _FakeRemoteCustomers remoteCustomers;
    late _FakeRemoteDebts remoteDebts;
    late DatabaseService dbService;
    late FirestoreService firestoreService;
    late CustomerRepository customerRepo;
    late DebtRepository debtRepo;
    int seq = 0;

    setUp(() {
      seq = 0;
      localDataSource = _InMemoryLocalDatabaseDataSource();
      remoteCustomers = _FakeRemoteCustomers();
      remoteDebts = _FakeRemoteDebts();
      dbService = DatabaseService(dataSource: localDataSource);
      firestoreService = FirestoreService(
        dataSource: remoteCustomers,
        debtDataSource: remoteDebts,
        currentUidProvider: () => 'owner-1',
        idGenerator: () => 'rec-${++seq}',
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
    });

    test('pelanggan dan utang dibuat saat offline tersimpan lokal dan disinkronkan tanpa duplikasi saat online',
        () async {
      remoteCustomers.isOffline = true;
      remoteDebts.isOffline = true;

      final cust = await customerRepo.createCustomer(
        name: 'Bu Siti',
        phone: '0811223344',
      );
      expect(customerRepo.lastReadFromOffline, isTrue);
      expect(remoteCustomers.storage, isEmpty);

      final debt = await debtRepo.createDebt(
        customerId: cust.id,
        description: 'Telur 2kg',
        totalAmount: 56000,
        transactionDate: DateTime(2026, 12, 16),
        dueDate: DateTime(2026, 12, 23),
      );
      expect(debt.syncStatus, SyncStatus.pendingCreate);
      expect(remoteDebts.storage, isEmpty);
      expect(await debtRepo.getPendingSyncCount(), 2);

      // Kembali online -> sinkronkan semua antrean
      remoteCustomers.isOffline = false;
      remoteDebts.isOffline = false;

      final syncResult = await debtRepo.syncPendingData();
      expect(syncResult.syncedCount, 2);
      expect(syncResult.failedCount, 0);
      expect(await debtRepo.getPendingSyncCount(), 0);

      // Data ada di Firestore dengan ID identik (tanpa duplikasi)
      expect(remoteCustomers.storage.keys, <String>[cust.id]);
      expect(remoteDebts.storage.keys, <String>[debt.id]);

      // Panggil ulang sync tidak membuat dokumen duplikat
      final secondSync = await debtRepo.syncPendingData();
      expect(secondSync.syncedCount, 0);
      expect(remoteCustomers.storage.length, 1);
      expect(remoteDebts.storage.length, 1);
    });

    test('BR-12 menolak hapus permanen utang yang sudah memiliki pembayaran',
        () async {
      final debt = await debtRepo.createDebt(
        customerId: 'cust-1',
        description: 'Kopi Sachet 1 Dus',
        totalAmount: 100000,
        transactionDate: DateTime(2026, 12, 10),
        dueDate: DateTime(2026, 12, 20),
      );
      await debtRepo.archiveDebt(debt.id);

      // Simulasikan pembayaran telah masuk pada rekaman lokal & remote
      final paidDebt = debt.copyWith(paidAmount: 40000, isArchived: true);
      await dbService.saveDebt(paidDebt);
      remoteDebts.storage[debt.id]!['paid_amount'] = 40000;

      expect(
        () => debtRepo.deleteDebt(debt.id),
        throwsA(isA<FirestoreServiceException>()),
      );
    });
  });
}
