import 'package:get/get.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/models/payment_model.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// Mengelola state riwayat pembayaran cicilan dan pencatatan pembayaran baru
/// untuk transaksi utang pelanggan (BR-06, BR-07, BR-08, BR-09, BR-10).
class PaymentController extends GetxController {
  PaymentController(
    this._paymentRepository, {
    DebtController? debtController,
    NotificationService? notificationService,
  })  : _debtController = debtController,
        _notificationService = notificationService;

  final PaymentRepository _paymentRepository;
  final DebtController? _debtController;
  final NotificationService? _notificationService;

  final RxList<PaymentModel> payments = <PaymentModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool isOfflineMode = false.obs;
  final RxnString errorMessage = RxnString();

  // --- VALIDASI INPUT PEMBAYARAN ---

  /// Memvalidasi nominal cicilan terhadap aturan bisnis BR-06, BR-07, dan BR-08.
  static String? validatePaymentAmount(
    String? value, {
    required int remainingAmount,
    required bool isPaidOff,
  }) {
    if (isPaidOff || remainingAmount <= 0) {
      return 'Transaksi sudah lunas dan tidak dapat menerima pembayaran tambahan.';
    }

    final cleaned = (value ?? '').replaceAll(RegExp(r'[^0-9\-]'), '').trim();
    if (cleaned.isEmpty) {
      return 'Nominal pembayaran wajib diisi.';
    }

    final parsed = int.tryParse(cleaned);
    if (parsed == null) {
      return 'Nominal pembayaran harus berupa angka bulat.';
    }
    if (parsed <= 0) {
      return 'Nominal pembayaran harus lebih besar dari 0.';
    }
    if (parsed > remainingAmount) {
      return 'Pembayaran melebihi sisa utang '
          '(${DebtController.formatRupiah(remainingAmount)}).';
    }
    return null;
  }

  static int? parseAmount(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '').trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  /// Membentuk URI WhatsApp (`https://wa.me/...`) dengan pesan pengingat sopan
  /// untuk pelanggan yang memiliki nomor telepon.
  static Uri? buildWhatsAppReminderUri({
    required String? phone,
    required String customerName,
    required DebtModel debt,
  }) {
    if (phone == null) return null;
    final digitsOnly = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;

    final String normalizedPhone;
    if (digitsOnly.startsWith('0')) {
      normalizedPhone = '62${digitsOnly.substring(1)}';
    } else if (digitsOnly.startsWith('62')) {
      normalizedPhone = digitsOnly;
    } else {
      normalizedPhone = '62$digitsOnly';
    }

    final message = 'Halo $customerName, mengingatkan catatan utang warung '
        'untuk "${debt.description}" dengan sisa '
        '${DebtController.formatRupiah(debt.remainingAmount)} '
        '(jatuh tempo ${DebtController.formatDate(debt.dueDate)}). '
        'Terima kasih.';

    return Uri.parse(
      'https://wa.me/$normalizedPhone?text=${Uri.encodeComponent(message)}',
    );
  }

  /// Membuka WhatsApp untuk mengirim pesan pengingat secara manual.
  Future<bool> openWhatsAppReminder({
    required String? phone,
    required String customerName,
    required DebtModel debt,
  }) async {
    final uri = buildWhatsAppReminderUri(
      phone: phone,
      customerName: customerName,
      debt: debt,
    );
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  void clearError() => errorMessage.value = null;

  /// Memuat riwayat pembayaran untuk satu transaksi utang dari Firestore/SQLite.
  Future<void> fetchPayments(String debtId) async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final fetched = await _paymentRepository.getPaymentsByDebt(debtId);
      payments.assignAll(fetched);
      isOfflineMode.value = _paymentRepository.lastReadFromOffline;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat riwayat pembayaran.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Mencatat pembayaran cicilan baru, memperbarui sisa utang & status secara
  /// otomatis, dan membatalkan pengingat jatuh tempo bila transaksi menjadi lunas.
  Future<PaymentRecordResult?> recordPayment({
    required DebtModel debt,
    required String amountText,
    required DateTime paymentDate,
  }) async {
    if (isSaving.value) return null;

    final validationError = validatePaymentAmount(
      amountText,
      remainingAmount: debt.remainingAmount,
      isPaidOff: debt.isPaidOff,
    );
    if (validationError != null) {
      errorMessage.value = validationError;
      return null;
    }

    final amount = parseAmount(amountText)!;
    isSaving.value = true;
    errorMessage.value = null;

    try {
      final result = await _paymentRepository.recordPayment(
        debt: debt,
        amount: amount,
        paymentDate: paymentDate,
      );

      payments.insert(0, result.payment);
      payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
      isOfflineMode.value = result.savedOffline;

      // Sinkronkan state DebtController & notifikasi (BR-10: batal jika lunas).
      final debtCtrl = _debtController ??
          (Get.isRegistered<DebtController>()
              ? Get.find<DebtController>()
              : null);
      if (debtCtrl != null) {
        await debtCtrl.applyUpdatedDebt(result.updatedDebt);
      } else if (_notificationService != null) {
        await _notificationService.scheduleDebtReminder(result.updatedDebt);
      }

      return result;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return null;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat menyimpan pembayaran.';
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  static String _messageFromException(FirestoreServiceException exception) {
    switch (exception.code) {
      case FirestoreErrorCode.unauthenticated:
        return 'Sesi login telah berakhir. Silakan masuk kembali.';
      case FirestoreErrorCode.unauthorized:
        return 'Anda tidak memiliki akses ke data pembayaran ini.';
      case FirestoreErrorCode.notFound:
        return 'Transaksi utang tidak ditemukan.';
      case FirestoreErrorCode.permissionDenied:
        return 'Akses ke data pembayaran ditolak.';
      case FirestoreErrorCode.unavailable:
        return 'Koneksi ke server gagal. Menggunakan penyimpanan lokal.';
      case FirestoreErrorCode.invalidData:
        return exception.message;
      case FirestoreErrorCode.unknown:
        return 'Terjadi kesalahan saat memproses pembayaran.';
    }
  }
}
