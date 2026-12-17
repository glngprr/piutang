import 'package:path/path.dart' as p;
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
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

  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async {
    final db = await _getDb();
    await db.insert(
      DatabaseService.customersTable,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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

      await txn.delete(
        DatabaseService.customersTable,
        where: 'user_id = ? AND is_archived = ? AND sync_status = ?',
        whereArgs: <Object?>[userId, isArchived ? 1 : 0, SyncStatus.synced],
      );

      for (final row in remoteRows) {
        final id = row['id'] as String?;
        if (id == null || pendingIds.contains(id)) continue;
        await txn.insert(
          DatabaseService.customersTable,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> upsertDebt(Map<String, dynamic> row) async {
    final db = await _getDb();
    await db.insert(
      DatabaseService.debtsTable,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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

      await txn.delete(
        DatabaseService.debtsTable,
        where: 'user_id = ? AND is_archived = ? AND sync_status = ?',
        whereArgs: <Object?>[userId, isArchived ? 1 : 0, SyncStatus.synced],
      );

      for (final row in remoteRows) {
        final id = row['id'] as String?;
        if (id == null || pendingIds.contains(id)) continue;
        await txn.insert(
          DatabaseService.debtsTable,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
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

  /// Menghitung total record (pelanggan + utang) yang menunggu sinkronisasi.
  Future<int> countPendingSync(String userId) async {
    final pendingCustomers = await _dataSource.getPendingCustomers(userId);
    final pendingDebts = await _dataSource.getPendingDebts(userId);
    return pendingCustomers.length + pendingDebts.length;
  }
}
