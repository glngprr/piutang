import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/firestore_service.dart';

/// Repository transaksi utang yang menghubungkan penyimpanan lokal SQLite
/// ([DatabaseService]) dengan Cloud Firestore ([FirestoreService]).
class DebtRepository {
  DebtRepository({
    required DatabaseService databaseService,
    required FirestoreService firestoreService,
    CustomerRepository? customerRepository,
  })  : _db = databaseService,
        _firestore = firestoreService,
        _customerRepository = customerRepository;

  final DatabaseService _db;
  final FirestoreService _firestore;
  final CustomerRepository? _customerRepository;

  bool lastReadFromOffline = false;

  String _requireUid() {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.unauthenticated,
        'Authenticated owner is required.',
      );
    }
    return uid;
  }

  /// Mengambil daftar transaksi utang aktif langsung dari SQLite tanpa menunggu jaringan.
  Future<List<DebtModel>> getLocalActiveDebts() {
    final uid = _requireUid();
    return _db.getActiveDebts(uid);
  }

  /// Mengambil daftar transaksi utang aktif, melakukan sinkronisasi antrean
  /// jika online, dan membaca cache SQLite bila offline.
  Future<List<DebtModel>> getActiveDebts({bool syncFirst = true}) async {
    final uid = _requireUid();
    try {
      if (syncFirst) {
        await syncPendingData();
      }
      final remote = await _firestore.getActiveDebts();
      await _db.cacheRemoteDebts(uid, remote, isArchived: false);
      lastReadFromOffline = false;
      return await _db.getActiveDebts(uid);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return _db.getActiveDebts(uid);
    }
  }

  /// Mengambil daftar transaksi utang terarsip dengan fallback SQLite.
  Future<List<DebtModel>> getArchivedDebts() async {
    final uid = _requireUid();
    try {
      await syncPendingData();
      final remote = await _firestore.getArchivedDebts();
      await _db.cacheRemoteDebts(uid, remote, isArchived: true);
      lastReadFromOffline = false;
      return await _db.getArchivedDebts(uid);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return _db.getArchivedDebts(uid);
    }
  }

  /// Mengambil seluruh utang untuk pelanggan tertentu dari lokal/remote.
  Future<List<DebtModel>> getDebtsByCustomer(String customerId) async {
    final uid = _requireUid();
    try {
      final remote = await _firestore.getActiveDebts();
      await _db.cacheRemoteDebts(uid, remote, isArchived: false);
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }
    return _db.getDebtsByCustomer(uid, customerId);
  }

  /// Mencatat transaksi utang baru ke SQLite terlebih dahulu lalu mengirim ke
  /// Cloud Firestore menggunakan ID yang sama agar bebas duplikasi.
  Future<DebtModel> createDebt({
    required String customerId,
    required String description,
    required int totalAmount,
    required DateTime transactionDate,
    required DateTime dueDate,
  }) async {
    final uid = _requireUid();
    final validCustomerId = customerId.trim();
    final validDescription = description.trim();
    if (validCustomerId.isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Pelanggan wajib dipilih.',
      );
    }
    if (validDescription.isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Deskripsi utang wajib diisi.',
      );
    }
    if (totalAmount <= 0) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Nominal utang harus lebih besar dari 0.',
      );
    }
    _validateDates(transactionDate, dueDate);

    final id = _firestore.nextClientId();
    final localDebt = DebtModel(
      id: id,
      userId: uid,
      customerId: validCustomerId,
      description: validDescription,
      totalAmount: totalAmount,
      paidAmount: 0,
      transactionDate: transactionDate,
      dueDate: dueDate,
      isArchived: false,
      syncStatus: SyncStatus.pendingCreate,
    );

    await _db.saveDebt(localDebt);

    try {
      // Pastikan data pelanggan yang belum tersinkron dikirim lebih dulu.
      if (_customerRepository != null) {
        await _customerRepository.syncPendingCustomers();
      }
      await _firestore.createDebt(
        customerId: validCustomerId,
        description: validDescription,
        totalAmount: totalAmount,
        transactionDate: transactionDate,
        dueDate: dueDate,
        debtId: id,
      );
      await _db.markDebtSynced(id);
      lastReadFromOffline = false;
      return localDebt.copyWith(syncStatus: SyncStatus.synced);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return localDebt;
    }
  }

  /// Memperbarui transaksi utang secara lokal dan menyinkronkan ke Firestore.
  Future<DebtModel> updateDebt({
    required String debtId,
    required String customerId,
    required String description,
    required int totalAmount,
    required DateTime transactionDate,
    required DateTime dueDate,
  }) async {
    final uid = _requireUid();
    final validCustomerId = customerId.trim();
    final validDescription = description.trim();
    if (validCustomerId.isEmpty || validDescription.isEmpty || totalAmount <= 0) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Data transaksi utang tidak valid.',
      );
    }
    _validateDates(transactionDate, dueDate);

    final existingLocal = await _db.getDebtById(debtId);
    if (existingLocal != null && totalAmount < existingLocal.paidAmount) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Nominal utang tidak boleh lebih kecil dari pembayaran yang sudah masuk.',
      );
    }

    final nextStatus = existingLocal?.syncStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    final updatedLocal = DebtModel(
      id: debtId,
      userId: uid,
      customerId: validCustomerId,
      description: validDescription,
      totalAmount: totalAmount,
      paidAmount: existingLocal?.paidAmount ?? 0,
      transactionDate: transactionDate,
      dueDate: dueDate,
      isArchived: existingLocal?.isArchived ?? false,
      syncStatus: nextStatus,
    );

    await _db.saveDebt(updatedLocal);

    try {
      if (nextStatus == SyncStatus.pendingCreate) {
        if (_customerRepository != null) {
          await _customerRepository.syncPendingCustomers();
        }
        await _firestore.createDebt(
          customerId: validCustomerId,
          description: validDescription,
          totalAmount: totalAmount,
          transactionDate: transactionDate,
          dueDate: dueDate,
          paidAmount: updatedLocal.paidAmount,
          debtId: debtId,
        );
        if (updatedLocal.isArchived) {
          await _firestore.archiveDebt(debtId);
        }
      } else {
        await _firestore.updateDebt(
          debtId: debtId,
          customerId: validCustomerId,
          description: validDescription,
          totalAmount: totalAmount,
          transactionDate: transactionDate,
          dueDate: dueDate,
        );
      }
      await _db.markDebtSynced(debtId);
      lastReadFromOffline = false;
      return updatedLocal.copyWith(syncStatus: SyncStatus.synced);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return updatedLocal;
    }
  }

  /// Mengarsipkan transaksi utang (soft delete) di SQLite dan Firestore.
  Future<void> archiveDebt(String debtId) async {
    _requireUid();
    final existingLocal = await _db.getDebtById(debtId);
    if (existingLocal != null) {
      final status = existingLocal.syncStatus == SyncStatus.pendingCreate
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingArchive;
      await _db.saveDebt(
        existingLocal.copyWith(isArchived: true, syncStatus: status),
      );
    }

    try {
      if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
        await _firestore.createDebt(
          customerId: existingLocal!.customerId,
          description: existingLocal.description,
          totalAmount: existingLocal.totalAmount,
          transactionDate: existingLocal.transactionDate,
          dueDate: existingLocal.dueDate,
          paidAmount: existingLocal.paidAmount,
          debtId: debtId,
        );
      }
      await _firestore.archiveDebt(debtId);
      if (existingLocal != null) {
        await _db.markDebtSynced(debtId);
      }
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }
  }

  /// Memulihkan transaksi utang terarsip ke daftar aktif.
  Future<DebtModel> restoreDebt(String debtId) async {
    _requireUid();
    final existingLocal = await _db.getDebtById(debtId);
    if (existingLocal != null) {
      final status = existingLocal.syncStatus == SyncStatus.pendingCreate
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingRestore;
      await _db.saveDebt(
        existingLocal.copyWith(isArchived: false, syncStatus: status),
      );
    }

    try {
      if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
        await _firestore.createDebt(
          customerId: existingLocal!.customerId,
          description: existingLocal.description,
          totalAmount: existingLocal.totalAmount,
          transactionDate: existingLocal.transactionDate,
          dueDate: existingLocal.dueDate,
          paidAmount: existingLocal.paidAmount,
          debtId: debtId,
        );
        await _db.markDebtSynced(debtId);
        lastReadFromOffline = false;
        return existingLocal.copyWith(
          isArchived: false,
          syncStatus: SyncStatus.synced,
        );
      }
      final restored = await _firestore.restoreDebt(debtId);
      final synced = restored.copyWith(syncStatus: SyncStatus.synced);
      await _db.saveDebt(synced);
      lastReadFromOffline = false;
      return synced;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      if (existingLocal != null) {
        return existingLocal.copyWith(isArchived: false);
      }
      rethrow;
    }
  }

  /// Menghapus permanen transaksi utang terarsip yang belum memiliki pembayaran
  /// (sesuai BR-12).
  Future<void> deleteDebt(String debtId) async {
    _requireUid();
    final existingLocal = await _db.getDebtById(debtId);
    if (existingLocal != null && existingLocal.hasPayments) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Riwayat transaksi yang sudah memiliki pembayaran tidak boleh dihapus permanen.',
      );
    }

    if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
      await _db.removeDebtLocally(debtId);
      return;
    }

    if (existingLocal != null) {
      await _db.saveDebt(
        existingLocal.copyWith(
          isArchived: true,
          syncStatus: SyncStatus.pendingDelete,
        ),
      );
    }

    try {
      await _firestore.deleteDebt(debtId);
      await _db.removeDebtLocally(debtId);
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }
  }

  /// Menjalankan sinkronisasi data lokal yang tertunda ke Cloud Firestore:
  /// pelanggan disinkronkan lebih dahulu sebelum transaksi utang.
  Future<SyncBatchResult> syncPendingData() async {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) {
      return const SyncBatchResult(syncedCount: 0, failedCount: 0);
    }

    int syncedCount = 0;
    int failedCount = 0;
    String? lastError;

    if (_customerRepository != null) {
      final customerResult = await _customerRepository.syncPendingCustomers();
      syncedCount += customerResult.syncedCount;
      failedCount += customerResult.failedCount;
      lastError = customerResult.errorMessage;
      if (customerResult.hasFailures && _customerRepository.lastReadFromOffline) {
        lastReadFromOffline = true;
        return SyncBatchResult(
          syncedCount: syncedCount,
          failedCount: failedCount,
          errorMessage: lastError,
        );
      }
    }

    final pendingDebts = await _db.getPendingDebts(uid);
    for (final debt in pendingDebts) {
      try {
        switch (debt.syncStatus) {
          case SyncStatus.pendingCreate:
            final pendingPaymentsSum =
                await _db.getPendingPaymentsSumForDebt(debt.id);
            final initialPaidAmount =
                (debt.paidAmount - pendingPaymentsSum).clamp(0, debt.totalAmount);
            await _firestore.createDebt(
              customerId: debt.customerId,
              description: debt.description,
              totalAmount: debt.totalAmount,
              transactionDate: debt.transactionDate,
              dueDate: debt.dueDate,
              paidAmount: initialPaidAmount,
              debtId: debt.id,
            );
            if (debt.isArchived) {
              await _firestore.archiveDebt(debt.id);
            }
            if (pendingPaymentsSum > 0) {
              await _db.saveDebt(
                debt.copyWith(syncStatus: SyncStatus.pendingUpdate),
              );
            } else {
              await _db.markDebtSynced(debt.id);
            }
            break;
          case SyncStatus.pendingUpdate:
            await _firestore.updateDebt(
              debtId: debt.id,
              customerId: debt.customerId,
              description: debt.description,
              totalAmount: debt.totalAmount,
              transactionDate: debt.transactionDate,
              dueDate: debt.dueDate,
            );
            await _db.markDebtSynced(debt.id);
            break;
          case SyncStatus.pendingArchive:
            await _firestore.archiveDebt(debt.id);
            await _db.markDebtSynced(debt.id);
            break;
          case SyncStatus.pendingRestore:
            await _firestore.restoreDebt(debt.id);
            await _db.markDebtSynced(debt.id);
            break;
          case SyncStatus.pendingDelete:
            await _firestore.deleteDebt(debt.id);
            await _db.removeDebtLocally(debt.id);
            break;
        }
        syncedCount++;
      } on FirestoreServiceException catch (e) {
        failedCount++;
        lastError = e.message;
        if (e.code == FirestoreErrorCode.unavailable) {
          lastReadFromOffline = true;
          break;
        }
      }
    }

    if (failedCount == 0) {
      lastReadFromOffline = false;
    }

    return SyncBatchResult(
      syncedCount: syncedCount,
      failedCount: failedCount,
      errorMessage: lastError,
    );
  }

  /// Menghitung jumlah seluruh perubahan lokal (pelanggan & utang) yang belum tersinkron.
  Future<int> getPendingSyncCount() {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) return Future<int>.value(0);
    return _db.countPendingSync(uid);
  }

  static void _validateDates(DateTime transactionDate, DateTime dueDate) {
    final txDay = DateTime(
      transactionDate.year,
      transactionDate.month,
      transactionDate.day,
    );
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    if (dueDay.isBefore(txDay)) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Tanggal jatuh tempo tidak boleh lebih awal dari tanggal transaksi.',
      );
    }
  }
}
