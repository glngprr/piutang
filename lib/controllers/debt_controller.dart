import 'package:get/get.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';

/// Mengelola state daftar utang pelanggan, validasi transaksi utang,
/// serta sinkronisasi antara SQLite dan Cloud Firestore.
class DebtController extends GetxController {
  DebtController(
    this._debtRepository, {
    CustomerRepository? customerRepository,
    FirestoreService? firestoreService,
    PaymentRepository? paymentRepository,
    NotificationService? notificationService,
  })  : _customerRepository = customerRepository,
        _firestoreService = firestoreService,
        _paymentRepository = paymentRepository,
        _notificationService = notificationService;

  final DebtRepository _debtRepository;
  final CustomerRepository? _customerRepository;
  final FirestoreService? _firestoreService;
  final PaymentRepository? _paymentRepository;
  final NotificationService? _notificationService;

  final RxList<DebtModel> debts = <DebtModel>[].obs;
  final RxList<DebtModel> archivedDebts = <DebtModel>[].obs;
  final RxList<CustomerModel> customers = <CustomerModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isLoadingArchived = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool isSyncing = false.obs;
  final RxBool isOfflineMode = false.obs;
  final RxInt pendingSyncCount = 0.obs;

  final RxnString errorMessage = RxnString();
  final Rxn<DebtStatus> statusFilter = Rxn<DebtStatus>();
  final RxString searchQuery = ''.obs;

  // --- VALIDASI INPUT UTANG ---

  static String? validateCustomerId(String? value) {
    if ((value?.trim() ?? '').isEmpty) {
      return 'Pelanggan wajib dipilih.';
    }
    return null;
  }

  static String? validateDescription(String? value) {
    if ((value?.trim() ?? '').isEmpty) {
      return 'Deskripsi utang wajib diisi.';
    }
    return null;
  }

  static String? validateTotalAmount(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[^0-9\-]'), '').trim();
    if (cleaned.isEmpty) {
      return 'Nominal utang wajib diisi.';
    }
    final parsed = int.tryParse(cleaned);
    if (parsed == null) {
      return 'Nominal utang harus berupa angka bulat.';
    }
    if (parsed <= 0) {
      return 'Nominal utang harus lebih besar dari 0.';
    }
    return null;
  }

  static int? parseTotalAmount(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '').trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  static String? validateDueDate(DateTime transactionDate, DateTime dueDate) {
    final txDay = DateTime(
      transactionDate.year,
      transactionDate.month,
      transactionDate.day,
    );
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    if (dueDay.isBefore(txDay)) {
      return 'Tanggal jatuh tempo tidak boleh lebih awal dari tanggal transaksi.';
    }
    return null;
  }

  /// Memformat nominal integer Rupiah menggunakan pemisah titik ribuan.
  static String formatRupiah(int amount) {
    final negative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromRight = digits.length - i;
      buffer.write(digits[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${negative ? '-' : ''}Rp$buffer';
  }

  /// Memformat tanggal lokal singkat (`dd/MM/yyyy`).
  static String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  void clearError() => errorMessage.value = null;

  void setStatusFilter(DebtStatus? filter) {
    statusFilter.value = filter;
  }

  void setSearchQuery(String query) {
    searchQuery.value = query;
  }

  /// Mencari pelanggan berdasarkan `customerId` di daftar lokal controller.
  CustomerModel? findCustomer(String customerId) {
    for (final c in customers) {
      if (c.id == customerId) return c;
    }
    return null;
  }

  /// Mengembalikan nama pelanggan terkait atau label fallback jika terarsip/hilang.
  String findCustomerName(String customerId) {
    return findCustomer(customerId)?.name ?? 'Pelanggan ($customerId)';
  }

  /// Daftar utang aktif setelah disaring status dan kata kunci pencarian.
  List<DebtModel> get filteredDebts {
    final filter = statusFilter.value;
    final query = searchQuery.value.trim().toLowerCase();
    return debts.where((debt) {
      if (filter != null && debt.resolveStatus() != filter) {
        return false;
      }
      if (query.isEmpty) return true;
      final customerName = findCustomerName(debt.customerId).toLowerCase();
      return debt.description.toLowerCase().contains(query) ||
          customerName.contains(query);
    }).toList();
  }

  /// Total seluruh sisa utang aktif (`int`).
  int get totalRemainingReceivables {
    int sum = 0;
    for (final debt in debts) {
      sum += debt.remainingAmount;
    }
    return sum;
  }

  /// Jumlah pelanggan unik yang masih memiliki sisa utang > 0.
  int get debtorsCount {
    return debts
        .where((d) => !d.isPaidOff)
        .map((d) => d.customerId)
        .toSet()
        .length;
  }

  Future<void> _refreshPendingCount() async {
    pendingSyncCount.value = await _debtRepository.getPendingSyncCount();
  }

  /// Memuat pelanggan aktif dan transaksi utang aktif (online -> cache SQLite,
  /// atau fallback ke SQLite jika sedang offline).
  Future<void> fetchDebts() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;

    try {
      await _loadCustomersInternal();
      final fetchedDebts = await _debtRepository.getActiveDebts();
      debts.assignAll(fetchedDebts);
      isOfflineMode.value = _debtRepository.lastReadFromOffline ||
          (_customerRepository?.lastReadFromOffline ?? false);
      await _refreshPendingCount();
      await _notificationService?.syncDebtReminders(
        debts,
        customerNameResolver: findCustomerName,
      );
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat data utang.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadCustomersInternal() async {
    if (_customerRepository != null) {
      final list = await _customerRepository.getActiveCustomers();
      customers.assignAll(list);
    } else if (_firestoreService != null) {
      final list = await _firestoreService.getActiveCustomers();
      customers.assignAll(list);
    }
  }

  /// Memuat daftar utang terarsip.
  Future<void> fetchArchivedDebts() async {
    if (isLoadingArchived.value) return;
    isLoadingArchived.value = true;
    errorMessage.value = null;

    try {
      if (customers.isEmpty) {
        await _loadCustomersInternal();
      }
      final result = await _debtRepository.getArchivedDebts();
      archivedDebts.assignAll(result);
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat arsip utang.';
    } finally {
      isLoadingArchived.value = false;
    }
  }

  /// Mencatat transaksi utang baru.
  Future<bool> addDebt({
    required String customerId,
    required String description,
    required String amountText,
    required DateTime transactionDate,
    required DateTime dueDate,
  }) async {
    if (isSaving.value) return false;

    final validationError = validateCustomerId(customerId) ??
        validateDescription(description) ??
        validateTotalAmount(amountText) ??
        validateDueDate(transactionDate, dueDate);

    if (validationError != null) {
      errorMessage.value = validationError;
      return false;
    }

    final totalAmount = parseTotalAmount(amountText)!;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      final created = await _debtRepository.createDebt(
        customerId: customerId,
        description: description.trim(),
        totalAmount: totalAmount,
        transactionDate: transactionDate,
        dueDate: dueDate,
      );
      debts.add(created);
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
      await _notificationService?.scheduleDebtReminder(
        created,
        customerName: findCustomerName(created.customerId),
      );
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat menyimpan transaksi utang.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Memperbarui transaksi utang yang sudah ada.
  Future<DebtModel?> updateDebt({
    required String debtId,
    required String customerId,
    required String description,
    required String amountText,
    required DateTime transactionDate,
    required DateTime dueDate,
  }) async {
    if (isSaving.value) return null;

    final validationError = validateCustomerId(customerId) ??
        validateDescription(description) ??
        validateTotalAmount(amountText) ??
        validateDueDate(transactionDate, dueDate);

    if (validationError != null) {
      errorMessage.value = validationError;
      return null;
    }

    final totalAmount = parseTotalAmount(amountText)!;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      final updated = await _debtRepository.updateDebt(
        debtId: debtId,
        customerId: customerId,
        description: description.trim(),
        totalAmount: totalAmount,
        transactionDate: transactionDate,
        dueDate: dueDate,
      );
      final idx = debts.indexWhere((d) => d.id == updated.id);
      if (idx != -1) {
        debts[idx] = updated;
      }
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
      await _notificationService?.scheduleDebtReminder(
        updated,
        customerName: findCustomerName(updated.customerId),
      );
      return updated;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return null;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memperbarui transaksi utang.';
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Mengarsipkan transaksi utang (soft delete).
  Future<bool> archiveDebt(String debtId) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      await _debtRepository.archiveDebt(debtId);
      debts.removeWhere((d) => d.id == debtId);
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
      await _notificationService?.cancelDebtReminder(debtId);
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat mengarsipkan utang.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Memulihkan transaksi utang terarsip ke daftar aktif.
  Future<bool> restoreDebt(String debtId) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      final restored = await _debtRepository.restoreDebt(debtId);
      archivedDebts.removeWhere((d) => d.id == debtId);
      if (!debts.any((d) => d.id == restored.id)) {
        debts.add(restored);
      }
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
      await _notificationService?.scheduleDebtReminder(
        restored,
        customerName: findCustomerName(restored.customerId),
      );
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memulihkan utang.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Menghapus permanen transaksi utang terarsip (ditolak bila sudah ada
  /// pembayaran sesuai BR-12).
  Future<bool> deleteDebt(String debtId) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      await _debtRepository.deleteDebt(debtId);
      archivedDebts.removeWhere((d) => d.id == debtId);
      isOfflineMode.value = _debtRepository.lastReadFromOffline;
      await _refreshPendingCount();
      await _notificationService?.cancelDebtReminder(debtId);
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat menghapus utang.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Memperbarui entri utang di daftar aktif (misalnya setelah pembayaran
  /// dicatat) serta menyelaraskan jadwal pengingat jatuh tempo (BR-10).
  Future<void> applyUpdatedDebt(DebtModel updatedDebt) async {
    final idx = debts.indexWhere((d) => d.id == updatedDebt.id);
    if (idx != -1) {
      debts[idx] = updatedDebt;
    }
    await _refreshPendingCount();
    await _notificationService?.scheduleDebtReminder(
      updatedDebt,
      customerName: findCustomerName(updatedDebt.customerId),
    );
  }

  /// Mengirim ulang seluruh data pending di SQLite ke Cloud Firestore.
  Future<SyncBatchResult> syncNow() async {
    if (isSyncing.value) {
      return const SyncBatchResult(syncedCount: 0, failedCount: 0);
    }
    isSyncing.value = true;
    errorMessage.value = null;

    try {
      final result = _paymentRepository != null
          ? await _paymentRepository.syncPendingPayments()
          : await _debtRepository.syncPendingData();
      isOfflineMode.value = _debtRepository.lastReadFromOffline ||
          (_paymentRepository?.lastReadFromOffline ?? false);
      if (!result.hasFailures) {
        final refreshed = await _debtRepository.getActiveDebts();
        debts.assignAll(refreshed);
        await _loadCustomersInternal();
        await _notificationService?.syncDebtReminders(
          debts,
          customerNameResolver: findCustomerName,
        );
      } else if (result.errorMessage != null) {
        errorMessage.value = result.errorMessage;
      }
      await _refreshPendingCount();
      return result;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return SyncBatchResult(
        syncedCount: 0,
        failedCount: 1,
        errorMessage: errorMessage.value,
      );
    } finally {
      isSyncing.value = false;
    }
  }

  static String _messageFromException(FirestoreServiceException exception) {
    switch (exception.code) {
      case FirestoreErrorCode.unauthenticated:
        return 'Sesi login telah berakhir. Silakan masuk kembali.';
      case FirestoreErrorCode.unauthorized:
        return 'Anda tidak memiliki akses ke transaksi utang ini.';
      case FirestoreErrorCode.notFound:
        return 'Transaksi utang tidak ditemukan.';
      case FirestoreErrorCode.permissionDenied:
        return 'Akses ke data utang ditolak.';
      case FirestoreErrorCode.unavailable:
        return 'Koneksi ke server gagal. Menggunakan penyimpanan lokal.';
      case FirestoreErrorCode.invalidData:
        return exception.message;
      case FirestoreErrorCode.unknown:
        return 'Terjadi kesalahan saat memproses data utang.';
    }
  }
}
