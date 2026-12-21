import 'package:get/get.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/firestore_service.dart';

/// Mengelola state daftar pelanggan aktif dan operasi CRUD pelanggan melalui
/// [CustomerRepository] (SQLite + Firestore) atau [FirestoreService].
class CustomerController extends GetxController {
  CustomerController(
    this._firestoreService, {
    CustomerRepository? repository,
  }) : _repository = repository;

  final FirestoreService _firestoreService;
  final CustomerRepository? _repository;

  /// `true` apabila data terakhir dibaca/disimpan dalam mode offline (SQLite).
  final RxBool isOfflineMode = false.obs;

  /// Daftar pelanggan aktif (`is_archived == false`) milik pemilik warung.
  final RxList<CustomerModel> customers = <CustomerModel>[].obs;

  /// Daftar pelanggan terarsip (`is_archived == true`) milik pemilik warung.
  final RxList<CustomerModel> archivedCustomers = <CustomerModel>[].obs;

  /// `true` saat sedang memuat daftar pelanggan aktif.
  final RxBool isLoading = false.obs;

  /// `true` saat sedang memuat daftar pelanggan terarsip.
  final RxBool isLoadingArchived = false.obs;

  /// `true` saat sedang menyimpan, memperbarui, atau mengarsipkan pelanggan.
  final RxBool isSaving = false.obs;

  /// Pesan error terakhir yang siap ditampilkan di UI (`null` jika tidak ada).
  final RxnString errorMessage = RxnString();

  /// Memvalidasi nama pelanggan sesuai ketentuan `docs/requirement.md`.
  static String? validateName(String? value) {
    if ((value?.trim() ?? '').isEmpty) {
      return 'Nama pelanggan wajib diisi.';
    }
    return null;
  }

  /// Menormalkan nomor telepon opsional: string kosong diubah menjadi `null`.
  static String? normalizePhone(String? phone) {
    if (phone == null) return null;
    final trimmed = phone.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  void clearError() => errorMessage.value = null;

  /// Memuat daftar pelanggan aktif dari [CustomerRepository] atau [FirestoreService].
  Future<void> fetchCustomers() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      final result = repo != null
          ? await repo.getActiveCustomers()
          : await _firestoreService.getActiveCustomers();
      if (repo != null) {
        isOfflineMode.value = repo.lastReadFromOffline;
      }
      customers.assignAll(result);
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat data pelanggan.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Memuat daftar pelanggan terarsip dari [CustomerRepository] atau [FirestoreService].
  Future<void> fetchArchivedCustomers() async {
    if (isLoadingArchived.value) return;
    isLoadingArchived.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      final result = repo != null
          ? await repo.getArchivedCustomers()
          : await _firestoreService.getArchivedCustomers();
      if (repo != null) {
        isOfflineMode.value = repo.lastReadFromOffline;
      }
      archivedCustomers.assignAll(result);
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memuat daftar arsip pelanggan.';
    } finally {
      isLoadingArchived.value = false;
    }
  }

  /// Menambahkan pelanggan baru dan memperbarui daftar aktif.
  /// Mengembalikan `true` jika berhasil, `false` jika validasi atau simpan gagal.
  Future<bool> addCustomer({
    required String name,
    String? phone,
  }) async {
    if (isSaving.value) return false;

    final nameError = validateName(name);
    if (nameError != null) {
      errorMessage.value = nameError;
      return false;
    }

    isSaving.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      final created = repo != null
          ? await repo.createCustomer(
              name: name.trim(),
              phone: normalizePhone(phone),
            )
          : await _firestoreService.createCustomer(
              name: name.trim(),
              phone: normalizePhone(phone),
            );
      if (repo != null) {
        isOfflineMode.value = repo.lastReadFromOffline;
      }
      customers.add(created);
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat menyimpan pelanggan.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Memperbarui data pelanggan yang ada dan menyinkronkan item di daftar aktif.
  /// Mengembalikan `true` jika berhasil.
  Future<bool> updateCustomer({
    required String customerId,
    required String name,
    String? phone,
  }) async {
    if (isSaving.value) return false;

    final nameError = validateName(name);
    if (nameError != null) {
      errorMessage.value = nameError;
      return false;
    }

    isSaving.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      final updated = repo != null
          ? await repo.updateCustomer(
              customerId: customerId,
              name: name.trim(),
              phone: normalizePhone(phone),
            )
          : await _firestoreService.updateCustomer(
              customerId: customerId,
              name: name.trim(),
              phone: normalizePhone(phone),
            );
      if (repo != null) {
        isOfflineMode.value = repo.lastReadFromOffline;
      }
      final index = customers.indexWhere((c) => c.id == updated.id);
      if (index != -1) {
        customers[index] = updated;
      }
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memperbarui pelanggan.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Mengarsipkan pelanggan (soft delete) dan menghapusnya dari daftar aktif.
  /// Mengembalikan `true` jika berhasil.
  Future<bool> archiveCustomer(String customerId) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      if (repo != null) {
        await repo.archiveCustomer(customerId);
        isOfflineMode.value = repo.lastReadFromOffline;
      } else {
        await _firestoreService.archiveCustomer(customerId);
      }
      customers.removeWhere((c) => c.id == customerId);
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat mengarsipkan pelanggan.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Memulihkan pelanggan terarsip ke daftar pelanggan aktif.
  /// Mengembalikan `true` jika berhasil.
  Future<bool> restoreCustomer(String customerId) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      final restored = repo != null
          ? await repo.restoreCustomer(customerId)
          : await _firestoreService.restoreCustomer(customerId);
      if (repo != null) {
        isOfflineMode.value = repo.lastReadFromOffline;
      }
      archivedCustomers.removeWhere((c) => c.id == customerId);
      if (!customers.any((c) => c.id == restored.id)) {
        customers.add(restored);
      }
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat memulihkan pelanggan.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Menghapus permanen pelanggan yang sudah diarsipkan dan menghapusnya
  /// dari daftar arsip lokal.
  Future<bool> deleteCustomer(String customerId) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    errorMessage.value = null;

    try {
      final repo = _repository;
      if (repo != null) {
        await repo.deleteCustomer(customerId);
        isOfflineMode.value = repo.lastReadFromOffline;
      } else {
        await _firestoreService.deleteCustomer(customerId);
      }
      archivedCustomers.removeWhere((c) => c.id == customerId);
      return true;
    } on FirestoreServiceException catch (e) {
      errorMessage.value = _messageFromException(e);
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan saat menghapus pelanggan.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  static String _messageFromException(FirestoreServiceException exception) {
    switch (exception.code) {
      case FirestoreErrorCode.unauthenticated:
        return 'Sesi login telah berakhir. Silakan masuk kembali.';
      case FirestoreErrorCode.unauthorized:
        return 'Anda tidak memiliki akses ke data pelanggan ini.';
      case FirestoreErrorCode.notFound:
        return 'Data pelanggan tidak ditemukan.';
      case FirestoreErrorCode.permissionDenied:
        return 'Akses ke data pelanggan ditolak.';
      case FirestoreErrorCode.unavailable:
        return 'Koneksi ke server gagal. Periksa jaringan Anda.';
      case FirestoreErrorCode.invalidData:
        return 'Data pelanggan tidak valid.';
      case FirestoreErrorCode.unknown:
        return 'Terjadi kesalahan saat memproses data pelanggan.';
    }
  }
}
