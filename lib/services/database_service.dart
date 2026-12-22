import 'package:path/path.dart' as p;
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/models/payment_model.dart';
import 'package:sqflite/sqflite.dart';

/// Rekaman pelanggan lokal yang menyimpan metadata arsip dan status sinkronisasi.
class LocalCustomerRecord {
  const LocalCustomerRecord({
    required this.customer,
    this.isArchived = false,
    this.syncStatus = SyncStatus.synced,
  });

  final CustomerModel customer;
  final bool isArchived;
  final String syncStatus;

  Map<String, dynamic> toSqliteMap({DateTime? updatedAt}) {
    return <String, dynamic>{
      'id': customer.id,
      'user_id': customer.userId,
      'name': customer.name,
      'phone': customer.phone,
      'is_archived': isArchived ? 1 : 0,
      'sync_status': syncStatus,
      'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  factory LocalCustomerRecord.fromSqliteMap(Map<String, dynamic> map) {
    return LocalCustomerRecord(
      customer: CustomerModel.fromMap(map),
      isArchived: map['is_archived'] == 1 || map['is_archived'] == true,
      syncStatus: (map['sync_status'] as String?) ?? SyncStatus.synced,
    );
  }
}

/// Abstraksi penyimpanan lokal agar [DatabaseService] mudah diuji dengan fake
/// in-memory maupun berjalan langsung di SQLite (`sqflite`).
abstract class LocalDatabaseDataSource {
  Future<void> upsertCustomer(Map<String, dynamic> row);

  Future<List<Map<String, dynamic>>> getCustomers(
    String userId, {
    required bool isArchived,
  });

  Future<List<Map<String, dynamic>>> getAllCustomers(String userId);

  Future<Map<String, dynamic>?> getCustomerById(String customerId);

  Future<List<Map<String, dynamic>>> getPendingCustomers(String userId);

  Future<void> updateCustomerSyncStatus(String customerId, String syncStatus);

  Future<void> deleteCustomerRow(String customerId);

  Future<void> replaceSyncedCustomers(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  });

  Future<void> upsertDebt(Map<String, dynamic> row);

  Future<List<Map<String, dynamic>>> getDebts(
    String userId, {
    required bool isArchived,
  });

  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  );

  Future<Map<String, dynamic>?> getDebtById(String debtId);

  Future<List<Map<String, dynamic>>> getPendingDebts(String userId);

  Future<void> updateDebtSyncStatus(String debtId, String syncStatus);

  Future<void> deleteDebtRow(String debtId);

  Future<void> replaceSyncedDebts(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  });

  Future<void> upsertPayment(Map<String, dynamic> row);

  Future<void> saveDebtAndPayment(
    Map<String, dynamic> debtRow,
    Map<String, dynamic> paymentRow,
  );

  Future<void> rollbackPaymentAndRestoreDebt({
    required String paymentId,
    required String debtId,
    Map<String, dynamic>? previousDebtRow,
  });

  Future<int> getPendingPaymentsSumForDebt(String debtId);

  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  );

  Future<List<Map<String, dynamic>>> getAllPayments(String userId);

  Future<Map<String, dynamic>?> getPaymentById(String paymentId);

  Future<List<Map<String, dynamic>>> getPendingPayments(String userId);

  Future<void> updatePaymentSyncStatus(String paymentId, String syncStatus);

  Future<void> deletePaymentRow(String paymentId);

  Future<void> replaceSyncedPaymentsByDebt(
    String userId,
    String debtId,
    List<Map<String, dynamic>> remoteRows,
  );
}

class _SqfliteLocalDataSource implements LocalDatabaseDataSource {
  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, DatabaseService.databaseName);

    _db = await openDatabase(
      dbPath,
      version: DatabaseService.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute(DatabaseService.createCustomersTableSql);
        await db.execute(DatabaseService.createDebtsTableSql);
        await db.execute(DatabaseService.createPaymentsTableSql);
        await db.execute(
          'CREATE INDEX idx_customers_user ON ${DatabaseService.customersTable} (user_id, is_archived)',
        );
        await db.execute(
          'CREATE INDEX idx_debts_user ON ${DatabaseService.debtsTable} (user_id, is_archived)',
        );
        await db.execute(
          'CREATE INDEX idx_debts_customer ON ${DatabaseService.debtsTable} (customer_id)',
        );
        await db.execute(
          'CREATE INDEX idx_payments_debt ON ${DatabaseService.paymentsTable} (debt_id)',
        );
      },
    );
    return _db!;
  }

  Future<void> _upsertWithoutDelete(
    DatabaseExecutor executor,
    String table,
    Map<String, dynamic> row,
  ) async {
    final id = row['id'];
    final updated = await executor.update(
      table,
      row,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (updated == 0) {
      await executor.insert(
        table,
        row,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }

  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async {
    final db = await _getDb();
    await _upsertWithoutDelete(db, DatabaseService.customersTable, row);
  }

  @override
  Future<List<Map<String, dynamic>>> getCustomers(
    String userId, {
    required bool isArchived,
  }) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.customersTable,
      where: 'user_id = ? AND is_archived = ? AND sync_status != ?',
      whereArgs: <Object?>[
        userId,
        isArchived ? 1 : 0,
        SyncStatus.pendingDelete,
      ],
      orderBy: 'name COLLATE NOCASE ASC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getAllCustomers(String userId) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.customersTable,
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object?>[userId, SyncStatus.pendingDelete],
      orderBy: 'name COLLATE NOCASE ASC',
    );
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final db = await _getDb();
    final rows = await db.query(
      DatabaseService.customersTable,
      where: 'id = ?',
      whereArgs: <Object?>[customerId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String userId) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.customersTable,
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object?>[userId, SyncStatus.synced],
      orderBy: 'updated_at ASC',
    );
  }

  @override
  Future<void> updateCustomerSyncStatus(
    String customerId,
    String syncStatus,
  ) async {
    final db = await _getDb();
    await db.update(
      DatabaseService.customersTable,
      <String, dynamic>{
        'sync_status': syncStatus,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[customerId],
    );
  }

  @override
  Future<void> deleteCustomerRow(String customerId) async {
    final db = await _getDb();
    await db.delete(
      DatabaseService.customersTable,
      where: 'id = ?',
      whereArgs: <Object?>[customerId],
    );
  }

  @override
  Future<void> replaceSyncedCustomers(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      final pendingRows = await txn.query(
        DatabaseService.customersTable,
        columns: <String>['id'],
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object?>[userId, SyncStatus.synced],
      );
      final pendingIds =
          pendingRows.map((row) => row['id'] as String).toSet();

      final remoteIds = <String>{};
      for (final row in remoteRows) {
        final id = row['id'] as String?;
        if (id == null) continue;
        remoteIds.add(id);
        if (pendingIds.contains(id)) continue;
        await _upsertWithoutDelete(txn, DatabaseService.customersTable, row);
      }

      final syncedRows = await txn.query(
        DatabaseService.customersTable,
        columns: <String>['id'],
        where: 'user_id = ? AND is_archived = ? AND sync_status = ?',
        whereArgs: <Object?>[userId, isArchived ? 1 : 0, SyncStatus.synced],
      );
      for (final row in syncedRows) {
        final id = row['id'] as String;
        if (remoteIds.contains(id)) continue;
        try {
          await txn.delete(
            DatabaseService.customersTable,
            where: 'id = ?',
            whereArgs: <Object?>[id],
          );
        } on DatabaseException {
          // Pertahankan baris yang masih direferensikan oleh utang (ON DELETE RESTRICT).
        }
      }
    });
  }

  @override
  Future<void> upsertDebt(Map<String, dynamic> row) async {
    final db = await _getDb();
    await _upsertWithoutDelete(db, DatabaseService.debtsTable, row);
  }

  @override
  Future<List<Map<String, dynamic>>> getDebts(
    String userId, {
    required bool isArchived,
  }) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.debtsTable,
      where: 'user_id = ? AND is_archived = ? AND sync_status != ?',
      whereArgs: <Object?>[
        userId,
        isArchived ? 1 : 0,
        SyncStatus.pendingDelete,
      ],
      orderBy: 'due_date ASC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.debtsTable,
      where:
          'user_id = ? AND customer_id = ? AND is_archived = 0 AND sync_status != ?',
      whereArgs: <Object?>[userId, customerId, SyncStatus.pendingDelete],
      orderBy: 'due_date ASC',
    );
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async {
    final db = await _getDb();
    final rows = await db.query(
      DatabaseService.debtsTable,
      where: 'id = ?',
      whereArgs: <Object?>[debtId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String userId) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.debtsTable,
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object?>[userId, SyncStatus.synced],
      orderBy: 'updated_at ASC',
    );
  }

  @override
  Future<void> updateDebtSyncStatus(String debtId, String syncStatus) async {
    final db = await _getDb();
    await db.update(
      DatabaseService.debtsTable,
      <String, dynamic>{
        'sync_status': syncStatus,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[debtId],
    );
  }

  @override
  Future<void> deleteDebtRow(String debtId) async {
    final db = await _getDb();
    await db.delete(
      DatabaseService.debtsTable,
      where: 'id = ?',
      whereArgs: <Object?>[debtId],
    );
  }

  @override
  Future<void> replaceSyncedDebts(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      final pendingRows = await txn.query(
        DatabaseService.debtsTable,
        columns: <String>['id'],
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object?>[userId, SyncStatus.synced],
      );
      final pendingIds =
          pendingRows.map((row) => row['id'] as String).toSet();

      final remoteIds = <String>{};
      for (final row in remoteRows) {
        final id = row['id'] as String?;
        if (id == null) continue;
        remoteIds.add(id);
        if (pendingIds.contains(id)) continue;
        await _upsertWithoutDelete(txn, DatabaseService.debtsTable, row);
      }

      final syncedRows = await txn.query(
        DatabaseService.debtsTable,
        columns: <String>['id'],
        where: 'user_id = ? AND is_archived = ? AND sync_status = ?',
        whereArgs: <Object?>[userId, isArchived ? 1 : 0, SyncStatus.synced],
      );
      for (final row in syncedRows) {
        final id = row['id'] as String;
        if (remoteIds.contains(id)) continue;
        try {
          await txn.delete(
            DatabaseService.debtsTable,
            where: 'id = ?',
            whereArgs: <Object?>[id],
          );
        } on DatabaseException {
          // Pertahankan baris utang yang masih direferensikan oleh riwayat pembayaran.
        }
      }
    });
  }

  @override
  Future<void> upsertPayment(Map<String, dynamic> row) async {
    final db = await _getDb();
    await _upsertWithoutDelete(db, DatabaseService.paymentsTable, row);
  }

  @override
  Future<void> saveDebtAndPayment(
    Map<String, dynamic> debtRow,
    Map<String, dynamic> paymentRow,
  ) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      await _upsertWithoutDelete(txn, DatabaseService.debtsTable, debtRow);
      await _upsertWithoutDelete(txn, DatabaseService.paymentsTable, paymentRow);
    });
  }

  @override
  Future<void> rollbackPaymentAndRestoreDebt({
    required String paymentId,
    required String debtId,
    Map<String, dynamic>? previousDebtRow,
  }) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseService.paymentsTable,
        where: 'id = ?',
        whereArgs: <Object?>[paymentId],
      );
      if (previousDebtRow != null) {
        await _upsertWithoutDelete(
          txn,
          DatabaseService.debtsTable,
          previousDebtRow,
        );
      } else {
        await txn.delete(
          DatabaseService.debtsTable,
          where: 'id = ?',
          whereArgs: <Object?>[debtId],
        );
      }
    });
  }

  @override
  Future<int> getPendingPaymentsSumForDebt(String debtId) async {
    final db = await _getDb();
    final rows = await db.query(
      DatabaseService.paymentsTable,
      columns: <String>['amount'],
      where: 'debt_id = ? AND sync_status != ?',
      whereArgs: <Object?>[debtId, SyncStatus.synced],
    );
    int sum = 0;
    for (final row in rows) {
      final amount = row['amount'];
      if (amount is int) {
        sum += amount;
      }
    }
    return sum;
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.paymentsTable,
      where: 'user_id = ? AND debt_id = ?',
      whereArgs: <Object?>[userId, debtId],
      orderBy: 'payment_date DESC, updated_at DESC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.paymentsTable,
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
      orderBy: 'payment_date DESC, updated_at DESC',
    );
  }

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    final db = await _getDb();
    final rows = await db.query(
      DatabaseService.paymentsTable,
      where: 'id = ?',
      whereArgs: <Object?>[paymentId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String userId) async {
    final db = await _getDb();
    return db.query(
      DatabaseService.paymentsTable,
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: <Object?>[userId, SyncStatus.synced],
      orderBy: 'updated_at ASC',
    );
  }

  @override
  Future<void> updatePaymentSyncStatus(
    String paymentId,
    String syncStatus,
  ) async {
    final db = await _getDb();
    await db.update(
      DatabaseService.paymentsTable,
      <String, dynamic>{
        'sync_status': syncStatus,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[paymentId],
    );
  }

  @override
  Future<void> deletePaymentRow(String paymentId) async {
    final db = await _getDb();
    await db.delete(
      DatabaseService.paymentsTable,
      where: 'id = ?',
      whereArgs: <Object?>[paymentId],
    );
  }

  @override
  Future<void> replaceSyncedPaymentsByDebt(
    String userId,
    String debtId,
    List<Map<String, dynamic>> remoteRows,
  ) async {
    final db = await _getDb();
    await db.transaction((txn) async {
      final pendingRows = await txn.query(
        DatabaseService.paymentsTable,
        columns: <String>['id'],
        where: 'user_id = ? AND debt_id = ? AND sync_status != ?',
        whereArgs: <Object?>[userId, debtId, SyncStatus.synced],
      );
      final pendingIds =
          pendingRows.map((row) => row['id'] as String).toSet();

      await txn.delete(
        DatabaseService.paymentsTable,
        where: 'user_id = ? AND debt_id = ? AND sync_status = ?',
        whereArgs: <Object?>[userId, debtId, SyncStatus.synced],
      );

      for (final row in remoteRows) {
        final id = row['id'] as String?;
        if (id == null || pendingIds.contains(id)) continue;
        await _upsertWithoutDelete(txn, DatabaseService.paymentsTable, row);
      }
    });
  }
}

/// Layanan basis data lokal SQLite untuk menyimpan data pelanggan dan utang
/// secara offline serta melacak antrean sinkronisasi ke Firestore.
class DatabaseService {
  DatabaseService({LocalDatabaseDataSource? dataSource})
      : _dataSource = dataSource ?? _SqfliteLocalDataSource();

  static const String databaseName = 'piutang_local.db';
  static const int databaseVersion = 1;

  static const String customersTable = 'customers';
  static const String debtsTable = 'debts';
  static const String paymentsTable = 'payments';

  static const String createCustomersTableSql = '''
    CREATE TABLE $customersTable (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      name TEXT NOT NULL,
      phone TEXT,
      is_archived INTEGER NOT NULL DEFAULT 0,
      sync_status TEXT NOT NULL DEFAULT '${SyncStatus.synced}',
      updated_at TEXT NOT NULL
    )
  ''';

  static const String createDebtsTableSql = '''
    CREATE TABLE $debtsTable (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      customer_id TEXT NOT NULL,
      description TEXT NOT NULL,
      total_amount INTEGER NOT NULL,
      paid_amount INTEGER NOT NULL DEFAULT 0,
      transaction_date TEXT NOT NULL,
      due_date TEXT NOT NULL,
      is_archived INTEGER NOT NULL DEFAULT 0,
      sync_status TEXT NOT NULL DEFAULT '${SyncStatus.synced}',
      updated_at TEXT NOT NULL,
      FOREIGN KEY (customer_id) REFERENCES $customersTable (id) ON DELETE RESTRICT
    )
  ''';

  static const String createPaymentsTableSql = '''
    CREATE TABLE $paymentsTable (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      debt_id TEXT NOT NULL,
      amount INTEGER NOT NULL,
      payment_date TEXT NOT NULL,
      sync_status TEXT NOT NULL DEFAULT '${SyncStatus.synced}',
      updated_at TEXT NOT NULL,
      FOREIGN KEY (debt_id) REFERENCES $debtsTable (id) ON DELETE RESTRICT
    )
  ''';

  final LocalDatabaseDataSource _dataSource;

  // --- OPERASI LOKAL PELANGGAN ---

  Future<void> saveCustomer(
    CustomerModel customer, {
    bool isArchived = false,
    String syncStatus = SyncStatus.synced,
  }) {
    final record = LocalCustomerRecord(
      customer: customer,
      isArchived: isArchived,
      syncStatus: syncStatus,
    );
    return _dataSource.upsertCustomer(record.toSqliteMap());
  }

  Future<List<CustomerModel>> getActiveCustomers(String userId) async {
    final rows = await _dataSource.getCustomers(userId, isArchived: false);
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<List<CustomerModel>> getArchivedCustomers(String userId) async {
    final rows = await _dataSource.getCustomers(userId, isArchived: true);
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<List<LocalCustomerRecord>> getAllCustomerRecords(String userId) async {
    final rows = await _dataSource.getAllCustomers(userId);
    return rows.map(LocalCustomerRecord.fromSqliteMap).toList();
  }

  Future<LocalCustomerRecord?> getCustomerRecordById(String customerId) async {
    final row = await _dataSource.getCustomerById(customerId);
    return row == null ? null : LocalCustomerRecord.fromSqliteMap(row);
  }

  Future<List<LocalCustomerRecord>> getPendingCustomerRecords(
    String userId,
  ) async {
    final rows = await _dataSource.getPendingCustomers(userId);
    return rows.map(LocalCustomerRecord.fromSqliteMap).toList();
  }

  Future<void> markCustomerSynced(String customerId) {
    return _dataSource.updateCustomerSyncStatus(customerId, SyncStatus.synced);
  }

  Future<void> removeCustomerLocally(String customerId) {
    return _dataSource.deleteCustomerRow(customerId);
  }

  Future<void> cacheRemoteCustomers(
    String userId,
    List<CustomerModel> customers, {
    required bool isArchived,
  }) {
    final rows = customers
        .map(
          (c) => LocalCustomerRecord(
            customer: c,
            isArchived: isArchived,
            syncStatus: SyncStatus.synced,
          ).toSqliteMap(),
        )
        .toList();
    return _dataSource.replaceSyncedCustomers(
      userId,
      rows,
      isArchived: isArchived,
    );
  }

  // --- OPERASI LOKAL UTANG (DEBTS) ---

  Future<void> saveDebt(DebtModel debt) {
    return _dataSource.upsertDebt(debt.toSqliteMap());
  }

  Future<List<DebtModel>> getActiveDebts(String userId) async {
    final rows = await _dataSource.getDebts(userId, isArchived: false);
    return rows.map(DebtModel.fromMap).toList();
  }

  Future<List<DebtModel>> getArchivedDebts(String userId) async {
    final rows = await _dataSource.getDebts(userId, isArchived: true);
    return rows.map(DebtModel.fromMap).toList();
  }

  Future<List<DebtModel>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
    final rows = await _dataSource.getDebtsByCustomer(userId, customerId);
    return rows.map(DebtModel.fromMap).toList();
  }

  Future<DebtModel?> getDebtById(String debtId) async {
    final row = await _dataSource.getDebtById(debtId);
    return row == null ? null : DebtModel.fromMap(row);
  }

  Future<List<DebtModel>> getPendingDebts(String userId) async {
    final rows = await _dataSource.getPendingDebts(userId);
    return rows.map(DebtModel.fromMap).toList();
  }

  Future<void> markDebtSynced(String debtId) {
    return _dataSource.updateDebtSyncStatus(debtId, SyncStatus.synced);
  }

  Future<void> removeDebtLocally(String debtId) {
    return _dataSource.deleteDebtRow(debtId);
  }

  Future<void> cacheRemoteDebts(
    String userId,
    List<DebtModel> debts, {
    required bool isArchived,
  }) {
    final rows = debts
        .map(
          (d) => d
              .copyWith(isArchived: isArchived, syncStatus: SyncStatus.synced)
              .toSqliteMap(),
        )
        .toList();
    return _dataSource.replaceSyncedDebts(
      userId,
      rows,
      isArchived: isArchived,
    );
  }

  // --- OPERASI LOKAL PEMBAYARAN (PAYMENTS) ---

  Future<void> savePayment(PaymentModel payment) {
    return _dataSource.upsertPayment(payment.toSqliteMap());
  }

  Future<void> saveDebtAndPayment(DebtModel debt, PaymentModel payment) {
    return _dataSource.saveDebtAndPayment(
      debt.toSqliteMap(),
      payment.toSqliteMap(),
    );
  }

  Future<void> rollbackPaymentAndRestoreDebt({
    required String paymentId,
    required String debtId,
    DebtModel? previousDebt,
  }) {
    return _dataSource.rollbackPaymentAndRestoreDebt(
      paymentId: paymentId,
      debtId: debtId,
      previousDebtRow: previousDebt?.toSqliteMap(),
    );
  }

  Future<int> getPendingPaymentsSumForDebt(String debtId) {
    return _dataSource.getPendingPaymentsSumForDebt(debtId);
  }

  Future<List<PaymentModel>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async {
    final rows = await _dataSource.getPaymentsByDebt(userId, debtId);
    final payments = rows.map(PaymentModel.fromMap).toList();
    payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return payments;
  }

  Future<List<PaymentModel>> getAllPayments(String userId) async {
    final rows = await _dataSource.getAllPayments(userId);
    final payments = rows.map(PaymentModel.fromMap).toList();
    payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return payments;
  }

  Future<PaymentModel?> getPaymentById(String paymentId) async {
    final row = await _dataSource.getPaymentById(paymentId);
    return row == null ? null : PaymentModel.fromMap(row);
  }

  Future<List<PaymentModel>> getPendingPayments(String userId) async {
    final rows = await _dataSource.getPendingPayments(userId);
    return rows.map(PaymentModel.fromMap).toList();
  }

  Future<void> markPaymentSynced(String paymentId) {
    return _dataSource.updatePaymentSyncStatus(paymentId, SyncStatus.synced);
  }

  Future<void> removePaymentLocally(String paymentId) {
    return _dataSource.deletePaymentRow(paymentId);
  }

  Future<void> cacheRemotePaymentsByDebt(
    String userId,
    String debtId,
    List<PaymentModel> payments,
  ) {
    final rows = payments
        .map((p) => p.copyWith(syncStatus: SyncStatus.synced).toSqliteMap())
        .toList();
    return _dataSource.replaceSyncedPaymentsByDebt(userId, debtId, rows);
  }

  /// Menghitung total record (pelanggan + utang + pembayaran) yang menunggu sinkronisasi.
  Future<int> countPendingSync(String userId) async {
    final pendingCustomers = await _dataSource.getPendingCustomers(userId);
    final pendingDebts = await _dataSource.getPendingDebts(userId);
    final pendingPayments = await _dataSource.getPendingPayments(userId);
    return pendingCustomers.length +
        pendingDebts.length +
        pendingPayments.length;
  }
}
