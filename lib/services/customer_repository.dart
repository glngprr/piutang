import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/firestore_service.dart';

/// Ringkasan hasil sinkronisasi data lokal ke Cloud Firestore.
class SyncBatchResult {
  const SyncBatchResult({
    required this.syncedCount,
    required this.failedCount,
    this.errorMessage,
  });

  final int syncedCount;
  final int failedCount;
  final String? errorMessage;

  bool get hasFailures => failedCount > 0;
}

/// Repository pelanggan yang mengoordinasikan SQLite ([DatabaseService])
/// dengan Cloud Firestore ([FirestoreService]) untuk mendukung mode online dan offline.
class CustomerRepository {
  CustomerRepository({
    required DatabaseService databaseService,
    required FirestoreService firestoreService,
  })  : _db = databaseService,
        _firestore = firestoreService;

  final DatabaseService _db;
  final FirestoreService _firestore;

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

  /// Mengambil daftar pelanggan aktif langsung dari SQLite tanpa menunggu jaringan.
  Future<List<CustomerModel>> getLocalActiveCustomers() {
    final uid = _requireUid();
    return _db.getActiveCustomers(uid);
  }

  /// Mengambil daftar pelanggan aktif. Jika sedang offline (`unavailable`),
  /// otomatis membaca cache lokal dari SQLite.
  Future<List<CustomerModel>> getActiveCustomers({bool syncFirst = true}) async {
    final uid = _requireUid();
    try {
      if (syncFirst) {
        await syncPendingCustomers();
      }
      final remote = await _firestore.getActiveCustomers();
      await _db.cacheRemoteCustomers(uid, remote, isArchived: false);
      lastReadFromOffline = false;
      return await _db.getActiveCustomers(uid);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return _db.getActiveCustomers(uid);
    }
  }

  /// Mengambil daftar pelanggan terarsip dengan fallback SQLite saat offline.
  Future<List<CustomerModel>> getArchivedCustomers() async {
    final uid = _requireUid();
    try {
      await syncPendingCustomers();
      final remote = await _firestore.getArchivedCustomers();
      await _db.cacheRemoteCustomers(uid, remote, isArchived: true);
      lastReadFromOffline = false;
      return await _db.getArchivedCustomers(uid);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return _db.getArchivedCustomers(uid);
    }
  }

  /// Membuat pelanggan baru secara lokal terlebih dahulu lalu menyinkronkan ke
  /// Firestore memakai ID yang sama agar retry tidak menimbulkan duplikasi.
  Future<CustomerModel> createCustomer({
    required String name,
    String? phone,
  }) async {
    final uid = _requireUid();
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Field "name" must not be empty.',
      );
    }
    final normalizedPhone = _normalizePhone(phone);
    final id = _firestore.nextClientId();
    final customer = CustomerModel(
      id: id,
      userId: uid,
      name: trimmedName,
      phone: normalizedPhone,
    );

    await _db.saveCustomer(
      customer,
      isArchived: false,
      syncStatus: SyncStatus.pendingCreate,
    );

    try {
      await _firestore.createCustomer(
        name: trimmedName,
        phone: normalizedPhone,
        customerId: id,
      );
      await _db.markCustomerSynced(id);
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }

    return customer;
  }

  /// Memperbarui pelanggan secara lokal dan mengirim ke Firestore jika online.
  Future<CustomerModel> updateCustomer({
    required String customerId,
    required String name,
    String? phone,
  }) async {
    final uid = _requireUid();
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Field "name" must not be empty.',
      );
    }
    final normalizedPhone = _normalizePhone(phone);

    final existingLocal = await _db.getCustomerRecordById(customerId);
    final nextPendingStatus =
        existingLocal?.syncStatus == SyncStatus.pendingCreate
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate;

    final updated = CustomerModel(
      id: customerId,
      userId: uid,
      name: trimmedName,
      phone: normalizedPhone,
    );

    await _db.saveCustomer(
      updated,
      isArchived: existingLocal?.isArchived ?? false,
      syncStatus: nextPendingStatus,
    );

    try {
      if (nextPendingStatus == SyncStatus.pendingCreate) {
        await _firestore.createCustomer(
          name: trimmedName,
          phone: normalizedPhone,
          customerId: customerId,
        );
        if (existingLocal?.isArchived == true) {
          await _firestore.archiveCustomer(customerId);
        }
      } else {
        await _firestore.updateCustomer(
          customerId: customerId,
          name: trimmedName,
          phone: normalizedPhone,
        );
      }
      await _db.markCustomerSynced(customerId);
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }

    return updated;
  }

  /// Mengarsipkan pelanggan (soft delete) di SQLite dan Firestore.
  Future<void> archiveCustomer(String customerId) async {
    _requireUid();
    final existingLocal = await _db.getCustomerRecordById(customerId);
    if (existingLocal != null) {
      final status = existingLocal.syncStatus == SyncStatus.pendingCreate
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingArchive;
      await _db.saveCustomer(
        existingLocal.customer,
        isArchived: true,
        syncStatus: status,
      );
    }

    try {
      if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
        await _firestore.createCustomer(
          name: existingLocal!.customer.name,
          phone: existingLocal.customer.phone,
          customerId: customerId,
        );
      }
      await _firestore.archiveCustomer(customerId);
      if (existingLocal != null) {
        await _db.markCustomerSynced(customerId);
      }
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }
  }

  /// Memulihkan pelanggan terarsip di SQLite dan Firestore.
  Future<CustomerModel> restoreCustomer(String customerId) async {
    _requireUid();
    final existingLocal = await _db.getCustomerRecordById(customerId);
    if (existingLocal != null) {
      final status = existingLocal.syncStatus == SyncStatus.pendingCreate
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingRestore;
      await _db.saveCustomer(
        existingLocal.customer,
        isArchived: false,
        syncStatus: status,
      );
    }

    try {
      if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
        await _firestore.createCustomer(
          name: existingLocal!.customer.name,
          phone: existingLocal.customer.phone,
          customerId: customerId,
        );
        await _db.markCustomerSynced(customerId);
        lastReadFromOffline = false;
        return existingLocal.customer;
      }
      final restored = await _firestore.restoreCustomer(customerId);
      await _db.saveCustomer(
        restored,
        isArchived: false,
        syncStatus: SyncStatus.synced,
      );
      lastReadFromOffline = false;
      return restored;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      if (existingLocal != null) {
        return existingLocal.customer;
      }
      rethrow;
    }
  }

  /// Menghapus permanen pelanggan terarsip. Jika masih dibuat offline, langsung
  /// dihapus secara lokal.
  Future<void> deleteCustomer(String customerId) async {
    final uid = _requireUid();
    final relatedDebts = await _db.getDebtsByCustomer(uid, customerId);
    if (relatedDebts.isNotEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Pelanggan yang masih memiliki transaksi utang tidak dapat dihapus permanen.',
      );
    }

    final existingLocal = await _db.getCustomerRecordById(customerId);
    if (existingLocal?.syncStatus == SyncStatus.pendingCreate) {
      await _db.removeCustomerLocally(customerId);
      return;
    }

    if (existingLocal != null) {
      await _db.saveCustomer(
        existingLocal.customer,
        isArchived: true,
        syncStatus: SyncStatus.pendingDelete,
      );
    }

    try {
      await _firestore.deleteCustomer(customerId);
      await _db.removeCustomerLocally(customerId);
      lastReadFromOffline = false;
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
    }
  }

  /// Mendorong seluruh antrean pelanggan offline ke Cloud Firestore.
  Future<SyncBatchResult> syncPendingCustomers() async {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) {
      return const SyncBatchResult(syncedCount: 0, failedCount: 0);
    }

    final pendingList = await _db.getPendingCustomerRecords(uid);
    int syncedCount = 0;
    int failedCount = 0;
    String? lastError;

    for (final record in pendingList) {
      final customer = record.customer;
      try {
        switch (record.syncStatus) {
          case SyncStatus.pendingCreate:
            await _firestore.createCustomer(
              name: customer.name,
              phone: customer.phone,
              customerId: customer.id,
            );
            if (record.isArchived) {
              await _firestore.archiveCustomer(customer.id);
            }
            await _db.markCustomerSynced(customer.id);
            break;
          case SyncStatus.pendingUpdate:
            await _firestore.updateCustomer(
              customerId: customer.id,
              name: customer.name,
              phone: customer.phone,
            );
            await _db.markCustomerSynced(customer.id);
            break;
          case SyncStatus.pendingArchive:
            await _firestore.archiveCustomer(customer.id);
            await _db.markCustomerSynced(customer.id);
            break;
          case SyncStatus.pendingRestore:
            await _firestore.restoreCustomer(customer.id);
            await _db.markCustomerSynced(customer.id);
            break;
          case SyncStatus.pendingDelete:
            await _firestore.deleteCustomer(customer.id);
            await _db.removeCustomerLocally(customer.id);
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

    if (failedCount == 0 && pendingList.isNotEmpty) {
      lastReadFromOffline = false;
    }

    return SyncBatchResult(
      syncedCount: syncedCount,
      failedCount: failedCount,
      errorMessage: lastError,
    );
  }

  static String? _normalizePhone(String? phone) {
    if (phone == null) return null;
    final trimmed = phone.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
