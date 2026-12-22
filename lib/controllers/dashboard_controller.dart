import 'dart:async';

import 'package:get/get.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';

/// Mengelola ringkasan Dashboard PIUTANG: total sisa piutang, jumlah pelanggan
/// berutang, daftar utang mendesak/terlambat, sinkronisasi offline, dan
/// pengingat notifikasi jatuh tempo.
class DashboardController extends GetxController {
  DashboardController({
    required DebtRepository debtRepository,
    required CustomerRepository customerRepository,
    PaymentRepository? paymentRepository,
    NotificationService? notificationService,
  })  : _debtRepository = debtRepository,
        _customerRepository = customerRepository,
        _paymentRepository = paymentRepository,
        _notificationService = notificationService;

  final DebtRepository _debtRepository;
  final CustomerRepository _customerRepository;
  final PaymentRepository? _paymentRepository;
  final NotificationService? _notificationService;

  final RxList<DebtModel> debts = <DebtModel>[].obs;
  final RxList<CustomerModel> customers = <CustomerModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isSyncing = false.obs;
  final RxBool isOfflineMode = false.obs;
  final RxInt pendingSyncCount = 0.obs;
  final RxInt scheduledReminderCount = 0.obs;
  final RxnString errorMessage = RxnString();

  /// Total seluruh sisa piutang aktif (`int` dalam Rupiah).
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

  /// Jumlah transaksi utang aktif yang belum lunas.
  int get unpaidDebtsCount => debts.where((d) => !d.isPaidOff).length;

  /// Jumlah transaksi utang aktif yang sudah lunas.
  int get paidOffDebtsCount => debts.where((d) => d.isPaidOff).length;

  /// Daftar transaksi utang yang telah melewati tanggal jatuh tempo.
  List<DebtModel> get overdueDebts {
    final list = debts.where((d) => d.isOverdue()).toList();
    list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return list;
  }

  /// Daftar transaksi utang belum lunas yang jatuh tempo dalam 7 hari ke depan.
  List<DebtModel> get dueSoonDebts {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(const Duration(days: 7));
    final list = debts.where((d) {
      if (d.isPaidOff || d.isOverdue(now)) return false;
      final due = DateTime(d.dueDate.year, d.dueDate.month, d.dueDate.day);
      return !due.isAfter(limit);
    }).toList();
    list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return list;
  }

  /// Gabungan transaksi terlambat dan mendekati jatuh tempo (maks. 5 item di ringkasan).
  List<DebtModel> get urgentDebts {
    final combined = <DebtModel>[...overdueDebts, ...dueSoonDebts];
    return combined;
  }

  CustomerModel? findCustomer(String customerId) {
    for (final c in customers) {
      if (c.id == customerId) return c;
    }
    return null;
  }

  String findCustomerName(String customerId) {
    return findCustomer(customerId)?.name ?? 'Pelanggan ($customerId)';
  }

  void clearError() => errorMessage.value = null;

  /// Memuat data Dashboard secara local-first dari SQLite terlebih dahulu
  /// agar tampilan langsung siap tanpa menunggu jaringan, lalu menjalankan
  /// sinkronisasi & pembaruan Firestore di latar belakang.
  Future<void> loadDashboard() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;

    var localLoaded = false;
    try {
      final localCustomers = await _customerRepository.getLocalActiveCustomers();
      final localDebts = await _debtRepository.getLocalActiveDebts();

      customers.assignAll(localCustomers);
      debts.assignAll(localDebts);
      pendingSyncCount.value = await _debtRepository.getPendingSyncCount();
      localLoaded = true;

      if (_notificationService != null) {
        final summary = await _notificationService.syncDebtReminders(
          debts,
          customerNameResolver: findCustomerName,
        );
        scheduledReminderCount.value = summary.scheduledCount;
      }
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat ringkasan dashboard.';
    } finally {
      isLoading.value = false;
    }

    if (localLoaded) {
      unawaited(syncNow(silentOffline: true));
    }
  }

  /// Menjalankan sinkronisasi penuh (`customers -> debts -> payments`).
  Future<SyncBatchResult> syncNow({bool silentOffline = false}) async {
    if (isSyncing.value) {
      return const SyncBatchResult(syncedCount: 0, failedCount: 0);
    }
    isSyncing.value = true;
    if (!silentOffline) {
      errorMessage.value = null;
    }

    try {
      final result = _paymentRepository != null
          ? await _paymentRepository.syncPendingPayments()
          : await _debtRepository.syncPendingData();
      isOfflineMode.value = _debtRepository.lastReadFromOffline ||
          (_paymentRepository?.lastReadFromOffline ?? false);

      if (!result.hasFailures) {
        final fetchedCustomers =
            await _customerRepository.getActiveCustomers(syncFirst: false);
        final fetchedDebts =
            await _debtRepository.getActiveDebts(syncFirst: false);
        customers.assignAll(fetchedCustomers);
        debts.assignAll(fetchedDebts);
        isOfflineMode.value = _debtRepository.lastReadFromOffline ||
            _customerRepository.lastReadFromOffline;
        if (_notificationService != null) {
          final summary = await _notificationService.syncDebtReminders(
            debts,
            customerNameResolver: findCustomerName,
          );
          scheduledReminderCount.value = summary.scheduledCount;
        }
      } else if (!silentOffline && result.errorMessage != null) {
        errorMessage.value = result.errorMessage;
      }

      pendingSyncCount.value = await _debtRepository.getPendingSyncCount();
      return result;
    } on FirestoreServiceException catch (e) {
      if (e.code == FirestoreErrorCode.unavailable) {
        isOfflineMode.value = true;
      }
      if (!silentOffline || e.code != FirestoreErrorCode.unavailable) {
        errorMessage.value = _messageFromException(e);
      }
      return SyncBatchResult(
        syncedCount: 0,
        failedCount: 1,
        errorMessage: _messageFromException(e),
      );
    } finally {
      isSyncing.value = false;
    }
  }

  /// Menguji alur notifikasi pengingat jatuh tempo secara instan.
  Future<bool> testDueReminderNotification() async {
    if (_notificationService == null) return false;
    final sample = urgentDebts.isNotEmpty
        ? urgentDebts.first
        : debts.firstWhereOrNull((d) => !d.isPaidOff);
    final sampleName =
        sample != null ? findCustomerName(sample.customerId) : null;
    final granted = await _notificationService.sendTestNotification(
      sampleDebt: sample,
      customerName: sampleName,
    );
    return granted;
  }

  static String _messageFromException(FirestoreServiceException exception) {
    switch (exception.code) {
      case FirestoreErrorCode.unauthenticated:
        return 'Sesi login telah berakhir. Silakan masuk kembali.';
      case FirestoreErrorCode.unauthorized:
        return 'Anda tidak memiliki akses ke data warung ini.';
      case FirestoreErrorCode.notFound:
        return 'Data tidak ditemukan.';
      case FirestoreErrorCode.permissionDenied:
        return 'Akses ke data ditolak.';
      case FirestoreErrorCode.unavailable:
        return 'Koneksi ke server gagal. Menampilkan data lokal SQLite.';
      case FirestoreErrorCode.invalidData:
        return exception.message;
      case FirestoreErrorCode.unknown:
        return 'Terjadi kesalahan saat memuat dashboard.';
    }
  }
}
