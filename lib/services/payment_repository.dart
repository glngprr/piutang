import 'package:piutang/models/debt_model.dart';
import 'package:piutang/models/payment_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';

/// Hasil pencatatan pembayaran yang berisi catatan cicilan baru beserta
/// status utang yang telah diperbarui (`paidAmount`, sisa, dan status).
class PaymentRecordResult {
  const PaymentRecordResult({
    required this.payment,
    required this.updatedDebt,
    required this.savedOffline,
  });

  final PaymentModel payment;
  final DebtModel updatedDebt;
  final bool savedOffline;
}

/// Repository pembayaran yang mengoordinasikan SQLite ([DatabaseService]) dan
/// Cloud Firestore ([FirestoreService]) untuk pencatatan cicilan, validasi
/// aturan bisnis (BR-06, BR-07, BR-08, BR-09), dan sinkronisasi berurutan
/// (`customers -> debts -> payments`).
class PaymentRepository {
  PaymentRepository({
    required DatabaseService databaseService,
    required FirestoreService firestoreService,
    DebtRepository? debtRepository,
  })  : _db = databaseService,
        _firestore = firestoreService,
        _debtRepository = debtRepository;

  final DatabaseService _db;
  final FirestoreService _firestore;
  final DebtRepository? _debtRepository;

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

  /// Mengambil riwayat pembayaran untuk satu transaksi utang.
  /// Jika offline (`unavailable`), membaca cache lokal dari SQLite.
  Future<List<PaymentModel>> getPaymentsByDebt(String debtId) async {
    final uid = _requireUid();
    try {
      await syncPendingPayments();
      final remote = await _firestore.getPaymentsByDebt(debtId);
      await _db.cacheRemotePaymentsByDebt(uid, debtId, remote);
      lastReadFromOffline = false;
      return await _db.getPaymentsByDebt(uid, debtId);
    } on FirestoreServiceException catch (e) {
      if (e.code != FirestoreErrorCode.unavailable) rethrow;
      lastReadFromOffline = true;
      return _db.getPaymentsByDebt(uid, debtId);
    }
  }

  /// Mengambil seluruh riwayat pembayaran lokal pemilik.
  Future<List<PaymentModel>> getLocalPayments(String debtId) async {
    final uid = _requireUid();
    return _db.getPaymentsByDebt(uid, debtId);
  }

  /// Mencatat pembayaran cicilan atau pelunasan.
  ///
  /// Aturan bisnis yang ditegakkan:
  /// - BR-06: nominal pembayaran harus lebih besar dari 0.
  /// - BR-08: transaksi yang sudah lunas tidak menerima pembayaran tambahan.
  /// - BR-07: pembayaran tidak boleh melebihi sisa utang.
  /// - BR-09: setiap pembayaran disimpan sebagai riwayat tersendiri.
  Future<PaymentRecordResult> recordPayment({
    required DebtModel debt,
    required int amount,
    required DateTime paymentDate,
  }) async {
    final uid = _requireUid();

    // Ambil snapshot lokal terbaru bila ada agar perhitungan selalu akurat.
    final existingLocalDebt = await _db.getDebtById(debt.id);
    final latestLocalDebt = existingLocalDebt ?? debt;

    if (latestLocalDebt.isArchived) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Transaksi utang yang diarsipkan tidak dapat menerima pembayaran.',
      );
    }
    if (latestLocalDebt.isPaidOff) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Transaksi sudah lunas dan tidak dapat menerima pembayaran tambahan.',
      );
    }
    if (amount <= 0) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Nominal pembayaran harus lebih besar dari 0.',
      );
    }
    if (amount > latestLocalDebt.remainingAmount) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Nominal pembayaran tidak boleh melebihi sisa utang.',
      );
    }

    final paymentId = _firestore.nextClientId();
    final newPaidAmount = latestLocalDebt.paidAmount + amount;

    final localPayment = PaymentModel(
      id: paymentId,
      userId: uid,
      debtId: latestLocalDebt.id,
      amount: amount,
      paymentDate: paymentDate,
      syncStatus: SyncStatus.pendingCreate,
    );

    final nextDebtSyncStatus =
        latestLocalDebt.syncStatus == SyncStatus.pendingCreate
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate;

    final updatedLocalDebt = latestLocalDebt.copyWith(
      paidAmount: newPaidAmount,
      syncStatus: nextDebtSyncStatus,
    );

    // Simpan pembaruan utang dan pembayaran secara atomik dalam 1 transaksi SQLite.
    await _db.saveDebtAndPayment(updatedLocalDebt, localPayment);

    try {
      // Pastikan pelanggan & utang yang masih pending tersinkron lebih dulu.
      if (_debtRepository != null) {
        final preSync = await _debtRepository.syncPendingData();
        if (preSync.hasFailures && _debtRepository.lastReadFromOffline) {
          lastReadFromOffline = true;
          return PaymentRecordResult(
            payment: localPayment,
            updatedDebt: updatedLocalDebt,
            savedOffline: true,
          );
        }
      }

      await _firestore.recordPayment(
        debtId: latestLocalDebt.id,
        amount: amount,
        paymentDate: paymentDate,
        paymentId: paymentId,
      );

      await _db.markPaymentSynced(paymentId);
      final remainingPending =
          await _db.getPendingPaymentsSumForDebt(latestLocalDebt.id);
      if (remainingPending == 0) {
        await _db.markDebtSynced(latestLocalDebt.id);
      }
      lastReadFromOffline = false;

      return PaymentRecordResult(
        payment: localPayment.copyWith(syncStatus: SyncStatus.synced),
        updatedDebt: updatedLocalDebt.copyWith(
          syncStatus: remainingPending == 0
              ? SyncStatus.synced
              : SyncStatus.pendingUpdate,
        ),
        savedOffline: false,
      );
    } on FirestoreServiceException catch (e) {
      if (e.code == FirestoreErrorCode.unavailable) {
        lastReadFromOffline = true;
        return PaymentRecordResult(
          payment: localPayment,
          updatedDebt: updatedLocalDebt,
          savedOffline: true,
        );
      }
      if (_isDefinitiveRejection(e.code)) {
        DebtModel? debtToRestore = existingLocalDebt;
        if (existingLocalDebt != null) {
          final currentDebtInDb = await _db.getDebtById(latestLocalDebt.id);
          if (currentDebtInDb != null &&
              currentDebtInDb.syncStatus != SyncStatus.pendingCreate) {
            debtToRestore = existingLocalDebt.copyWith(
              syncStatus: currentDebtInDb.syncStatus,
            );
          }
        }
        await _db.rollbackPaymentAndRestoreDebt(
          paymentId: paymentId,
          debtId: latestLocalDebt.id,
          previousDebt: debtToRestore,
        );
      }
      rethrow;
    }
  }

  static bool _isDefinitiveRejection(FirestoreErrorCode code) {
    switch (code) {
      case FirestoreErrorCode.unauthenticated:
      case FirestoreErrorCode.unauthorized:
      case FirestoreErrorCode.notFound:
      case FirestoreErrorCode.permissionDenied:
      case FirestoreErrorCode.invalidData:
        return true;
      case FirestoreErrorCode.unavailable:
      case FirestoreErrorCode.unknown:
        return false;
    }
  }

  /// Menyinkronkan seluruh antrean lokal secara berurutan:
  /// `customers -> debts -> payments`, tanpa duplikasi pada retry.
  Future<SyncBatchResult> syncPendingPayments() async {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) {
      return const SyncBatchResult(syncedCount: 0, failedCount: 0);
    }

    int syncedCount = 0;
    int failedCount = 0;
    String? lastError;

    if (_debtRepository != null) {
      final debtResult = await _debtRepository.syncPendingData();
      syncedCount += debtResult.syncedCount;
      failedCount += debtResult.failedCount;
      lastError = debtResult.errorMessage;
      if (debtResult.hasFailures && _debtRepository.lastReadFromOffline) {
        lastReadFromOffline = true;
        return SyncBatchResult(
          syncedCount: syncedCount,
          failedCount: failedCount,
          errorMessage: lastError,
        );
      }
    }

    final pendingPayments = await _db.getPendingPayments(uid);
    for (final payment in pendingPayments) {
      try {
        await _firestore.recordPayment(
          debtId: payment.debtId,
          amount: payment.amount,
          paymentDate: payment.paymentDate,
          paymentId: payment.id,
        );
        await _db.markPaymentSynced(payment.id);
        final remainingPending =
            await _db.getPendingPaymentsSumForDebt(payment.debtId);
        if (remainingPending == 0) {
          final localDebt = await _db.getDebtById(payment.debtId);
          if (localDebt != null && localDebt.syncStatus != SyncStatus.synced) {
            await _db.markDebtSynced(localDebt.id);
          }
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

  /// Menghitung total perubahan lokal tertunda (pelanggan + utang + pembayaran).
  Future<int> getPendingSyncCount() {
    final uid = _firestore.currentUid;
    if (uid == null || uid.trim().isEmpty) return Future<int>.value(0);
    return _db.countPendingSync(uid);
  }
}
