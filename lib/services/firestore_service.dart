import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/models/payment_model.dart';

/// Kode error terstruktur untuk operasi [FirestoreService].
enum FirestoreErrorCode {
  unauthenticated,
  notFound,
  unauthorized,
  permissionDenied,
  unavailable,
  invalidData,
  unknown,
}

/// Exception non-UI yang dilempar oleh [FirestoreService].
class FirestoreServiceException implements Exception {
  const FirestoreServiceException(
    this.code,
    this.message, {
    this.cause,
  });

  final FirestoreErrorCode code;
  final String message;
  final Object? cause;

  @override
  String toString() => 'FirestoreServiceException(${code.name}): $message';
}

/// Abstraksi akses dokumen pelanggan agar [FirestoreService] dapat diuji
/// tanpa ketergantungan koneksi Firebase secara langsung.
abstract class CustomerDataSource {
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  );

  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId);

  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId);

  Future<Map<String, dynamic>?> getCustomerById(String customerId);

  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  );

  Future<void> archiveCustomer(String customerId);

  Future<void> restoreCustomer(String customerId);

  Future<void> deleteCustomer(String customerId);
}

class _FirebaseCustomerDataSource implements CustomerDataSource {
  _FirebaseCustomerDataSource(
    this._firestoreProvider, {
    Duration timeout = FirestoreService.defaultOperationTimeout,
  }) : _timeout = timeout;

  final FirebaseFirestore Function() _firestoreProvider;
  final Duration _timeout;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestoreProvider().collection(FirestoreService.customersCollection);

  @override
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) {
    return _collection.doc(customerId).set(data).timeout(_timeout);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('is_archived', isEqualTo: false)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('is_archived', isEqualTo: true)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final doc = await _collection.doc(customerId).get().timeout(_timeout);
    if (!doc.exists) return null;

    final raw = doc.data();
    if (raw == null) return null;

    final data = Map<String, dynamic>.from(raw);
    data['id'] ??= doc.id;
    return data;
  }

  @override
  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) {
    return _collection.doc(customerId).update(data).timeout(_timeout);
  }

  @override
  Future<void> archiveCustomer(String customerId) {
    return _collection.doc(customerId).update(<String, dynamic>{
      'is_archived': true,
    }).timeout(_timeout);
  }

  @override
  Future<void> restoreCustomer(String customerId) {
    return _collection.doc(customerId).update(<String, dynamic>{
      'is_archived': false,
    }).timeout(_timeout);
  }

  @override
  Future<void> deleteCustomer(String customerId) {
    return _collection.doc(customerId).delete().timeout(_timeout);
  }
}

/// Abstraksi akses dokumen utang agar [FirestoreService] dapat diuji tanpa
/// ketergantungan koneksi Firebase secara langsung.
abstract class DebtDataSource {
  Future<void> createDebt(String debtId, Map<String, dynamic> data);

  Future<List<Map<String, dynamic>>> getActiveDebts(String userId);

  Future<List<Map<String, dynamic>>> getArchivedDebts(String userId);

  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  );

  Future<Map<String, dynamic>?> getDebtById(String debtId);

  Future<void> updateDebt(String debtId, Map<String, dynamic> data);

  Future<void> archiveDebt(String debtId);

  Future<void> restoreDebt(String debtId);

  Future<void> deleteDebt(String debtId);
}

class _FirebaseDebtDataSource implements DebtDataSource {
  _FirebaseDebtDataSource(
    this._firestoreProvider, {
    Duration timeout = FirestoreService.defaultOperationTimeout,
  }) : _timeout = timeout;

  final FirebaseFirestore Function() _firestoreProvider;
  final Duration _timeout;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestoreProvider().collection(FirestoreService.debtsCollection);

  @override
  Future<void> createDebt(String debtId, Map<String, dynamic> data) {
    return _collection.doc(debtId).set(data).timeout(_timeout);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String userId) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('is_archived', isEqualTo: false)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String userId) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('is_archived', isEqualTo: true)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('customer_id', isEqualTo: customerId)
        .where('is_archived', isEqualTo: false)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async {
    final doc = await _collection.doc(debtId).get().timeout(_timeout);
    if (!doc.exists) return null;

    final raw = doc.data();
    if (raw == null) return null;

    final data = Map<String, dynamic>.from(raw);
    data['id'] ??= doc.id;
    return data;
  }

  @override
  Future<void> updateDebt(String debtId, Map<String, dynamic> data) {
    return _collection.doc(debtId).update(data).timeout(_timeout);
  }

  @override
  Future<void> archiveDebt(String debtId) {
    return _collection.doc(debtId).update(<String, dynamic>{
      'is_archived': true,
    }).timeout(_timeout);
  }

  @override
  Future<void> restoreDebt(String debtId) {
    return _collection.doc(debtId).update(<String, dynamic>{
      'is_archived': false,
    }).timeout(_timeout);
  }

  @override
  Future<void> deleteDebt(String debtId) {
    return _collection.doc(debtId).delete().timeout(_timeout);
  }
}

/// Abstraksi akses dokumen pembayaran agar [FirestoreService] dapat diuji
/// tanpa ketergantungan koneksi Firebase secara langsung.
abstract class PaymentDataSource {
  Future<void> createPaymentAndUpdateDebt({
    required String paymentId,
    required Map<String, dynamic> paymentData,
    required String debtId,
    required int newPaidAmount,
  });

  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  );

  Future<List<Map<String, dynamic>>> getAllPayments(String userId);

  Future<Map<String, dynamic>?> getPaymentById(String paymentId);
}

class _FirebasePaymentDataSource implements PaymentDataSource {
  _FirebasePaymentDataSource(
    this._firestoreProvider, {
    Duration timeout = FirestoreService.defaultOperationTimeout,
  }) : _timeout = timeout;

  final FirebaseFirestore Function() _firestoreProvider;
  final Duration _timeout;

  CollectionReference<Map<String, dynamic>> get _paymentsCollection =>
      _firestoreProvider().collection(FirestoreService.paymentsCollection);

  CollectionReference<Map<String, dynamic>> get _debtsCollection =>
      _firestoreProvider().collection(FirestoreService.debtsCollection);

  @override
  Future<void> createPaymentAndUpdateDebt({
    required String paymentId,
    required Map<String, dynamic> paymentData,
    required String debtId,
    required int newPaidAmount,
  }) async {
    await _firestoreProvider().runTransaction((txn) async {
      final paymentRef = _paymentsCollection.doc(paymentId);
      final debtRef = _debtsCollection.doc(debtId);

      final paymentSnap = await txn.get(paymentRef);
      if (paymentSnap.exists) {
        final existing = paymentSnap.data();
        if (existing != null &&
            _isMatchingPaymentPayload(existing, paymentData)) {
          return;
        }
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'ID pembayaran sudah digunakan dengan data yang berbeda.',
        );
      }

      final debtSnap = await txn.get(debtRef);
      final debtData = debtSnap.data();
      if (!debtSnap.exists || debtData == null) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.notFound,
          'Transaksi utang tidak ditemukan.',
        );
      }
      if (debtData['user_id'] != paymentData['user_id']) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Debt document does not belong to the authenticated owner.',
        );
      }
      if (debtData['is_archived'] == true) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Transaksi utang yang diarsipkan tidak dapat menerima pembayaran.',
        );
      }

      final totalAmount = debtData['total_amount'] as int;
      final currentPaid = debtData['paid_amount'] as int? ?? 0;
      final amount = paymentData['amount'] as int;
      if (currentPaid >= totalAmount) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Transaksi sudah lunas dan tidak dapat menerima pembayaran tambahan.',
        );
      }
      if (amount > totalAmount - currentPaid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Nominal pembayaran tidak boleh melebihi sisa utang.',
        );
      }

      txn.set(paymentRef, paymentData);
      txn.update(debtRef, <String, dynamic>{
        'paid_amount': currentPaid + amount,
        'last_payment_id': paymentId,
      });
    }).timeout(_timeout);
  }

  static bool _isMatchingPaymentPayload(
    Map<String, dynamic> existing,
    Map<String, dynamic> expected,
  ) {
    if (existing['user_id'] != expected['user_id'] ||
        existing['debt_id'] != expected['debt_id'] ||
        existing['amount'] != expected['amount']) {
      return false;
    }
    final existingDate = DateTime.tryParse(
      existing['payment_date']?.toString() ?? '',
    );
    final expectedDate = DateTime.tryParse(
      expected['payment_date']?.toString() ?? '',
    );
    if (existingDate == null || expectedDate == null) {
      return existing['payment_date'] == expected['payment_date'];
    }
    return existingDate.isAtSameMomentAs(expectedDate);
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async {
    final snapshot = await _paymentsCollection
        .where('user_id', isEqualTo: userId)
        .where('debt_id', isEqualTo: debtId)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async {
    final snapshot = await _paymentsCollection
        .where('user_id', isEqualTo: userId)
        .get()
        .timeout(_timeout);

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    final doc = await _paymentsCollection.doc(paymentId).get().timeout(_timeout);
    if (!doc.exists) return null;

    final raw = doc.data();
    if (raw == null) return null;

    final data = Map<String, dynamic>.from(raw);
    data['id'] ??= doc.id;
    return data;
  }
}

/// Layanan akses data pelanggan, transaksi utang, dan pembayaran di Cloud Firestore
/// dengan isolasi per pemilik (`user_id`) dan kebijakan arsip (soft delete).
class FirestoreService {
  FirestoreService({
    CustomerDataSource? dataSource,
    DebtDataSource? debtDataSource,
    PaymentDataSource? paymentDataSource,
    String? Function()? currentUidProvider,
    String Function()? idGenerator,
  })  : _dataSource = dataSource ??
            _FirebaseCustomerDataSource(() => FirebaseFirestore.instance),
        _debtDataSource = debtDataSource ??
            _FirebaseDebtDataSource(() => FirebaseFirestore.instance),
        _paymentDataSource = paymentDataSource ??
            _FirebasePaymentDataSource(() => FirebaseFirestore.instance),
        _currentUidProvider = currentUidProvider ??
            (() => FirebaseAuth.instance.currentUser?.uid),
        _idGenerator = idGenerator ?? generateClientId;

  static const Duration defaultOperationTimeout = Duration(seconds: 10);

  static const String customersCollection = 'customers';
  static const String debtsCollection = 'debts';
  static const String paymentsCollection = 'payments';

  final CustomerDataSource _dataSource;
  final DebtDataSource _debtDataSource;
  final PaymentDataSource _paymentDataSource;
  final String? Function() _currentUidProvider;
  final String Function() _idGenerator;

  /// UID pemilik warung yang sedang login (`null` jika belum login).
  String? get currentUid => _currentUidProvider();

  /// Menghasilkan ID unik baru sesuai generator yang aktif.
  String nextClientId() => _idGenerator();

  /// Menghasilkan ID pelanggan stabil berformat UUID v4 menggunakan
  /// [Random.secure] agar aman dipakai lintas SQLite dan Firestore.
  static String generateClientId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  String _requireAuthenticatedUid() {
    final uid = _currentUidProvider();
    if (uid == null || uid.trim().isEmpty) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.unauthenticated,
        'Authenticated owner is required.',
      );
    }
    return uid;
  }

  String _requireNonEmpty(String value, String fieldName) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Field "$fieldName" must not be empty.',
      );
    }
    return trimmed;
  }

  String? _normalizeOptionalPhone(String? phone) {
    if (phone == null) return null;
    final trimmed = phone.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Never _rethrowMapped(Object error) {
    if (error is FirestoreServiceException) throw error;
    if (error is TimeoutException) {
      throw FirestoreServiceException(
        FirestoreErrorCode.unavailable,
        'Waktu koneksi ke server habis. Periksa jaringan Anda.',
        cause: error,
      );
    }
    if (error is FormatException) {
      throw FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        error.message,
        cause: error,
      );
    }
    if (error is FirebaseException) {
      throw FirestoreServiceException(
        _mapFirebaseCode(error.code),
        error.message ?? 'Firestore error (${error.code}).',
        cause: error,
      );
    }
    throw FirestoreServiceException(
      FirestoreErrorCode.unknown,
      'Unexpected Firestore service error.',
      cause: error,
    );
  }

  static FirestoreErrorCode _mapFirebaseCode(String code) {
    switch (code) {
      case 'permission-denied':
        return FirestoreErrorCode.permissionDenied;
      case 'not-found':
        return FirestoreErrorCode.notFound;
      case 'unavailable':
      case 'deadline-exceeded':
      case 'aborted':
        return FirestoreErrorCode.unavailable;
      case 'invalid-argument':
        return FirestoreErrorCode.invalidData;
      case 'unauthenticated':
        return FirestoreErrorCode.unauthenticated;
      default:
        return FirestoreErrorCode.unknown;
    }
  }

  /// Membuat pelanggan baru untuk pemilik yang sedang login dengan
  /// `is_archived: false`.
  Future<CustomerModel> createCustomer({
    required String name,
    String? phone,
    String? customerId,
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validName = _requireNonEmpty(name, 'name');
      final normalizedPhone = _normalizeOptionalPhone(phone);
      final targetId = (customerId != null && customerId.trim().isNotEmpty)
          ? customerId.trim()
          : _idGenerator();

      final customer = CustomerModel(
        id: targetId,
        userId: uid,
        name: validName,
        phone: normalizedPhone,
      );

      final payload = customer.toMap()
        ..['is_archived'] = false;

      await _dataSource.createCustomer(targetId, payload);
      return customer;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil daftar pelanggan aktif (`is_archived == false`) milik pemilik
  /// yang sedang login.
  Future<List<CustomerModel>> getActiveCustomers() async {
    try {
      final uid = _requireAuthenticatedUid();
      final docs = await _dataSource.getActiveCustomers(uid);

      final customers = <CustomerModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Customer document does not belong to the authenticated owner.',
          );
        }
        if (doc['is_archived'] == true) continue;
        customers.add(CustomerModel.fromMap(doc));
      }
      return customers;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil daftar pelanggan terarsip (`is_archived == true`) milik pemilik
  /// yang sedang login.
  Future<List<CustomerModel>> getArchivedCustomers() async {
    try {
      final uid = _requireAuthenticatedUid();
      final docs = await _dataSource.getArchivedCustomers(uid);

      final customers = <CustomerModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Customer document does not belong to the authenticated owner.',
          );
        }
        if (doc['is_archived'] != true) continue;
        customers.add(CustomerModel.fromMap(doc));
      }
      return customers;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil pelanggan berdasarkan ID dokumen, termasuk yang sudah diarsipkan,
  /// setelah memverifikasi kepemilikan. Mengembalikan `null` jika tidak ada.
  Future<CustomerModel?> getCustomerById(String customerId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(customerId, 'customerId');
      final doc = await _dataSource.getCustomerById(validId);
      if (doc == null) return null;

      if (doc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Customer document does not belong to the authenticated owner.',
        );
      }

      return CustomerModel.fromMap(doc);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Memperbarui `name` dan `phone` pelanggan milik pemilik yang sedang login
  /// tanpa mengubah `id`, `user_id`, maupun status `is_archived`.
  Future<CustomerModel> updateCustomer({
    required String customerId,
    required String name,
    String? phone,
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(customerId, 'customerId');
      final validName = _requireNonEmpty(name, 'name');
      final normalizedPhone = _normalizeOptionalPhone(phone);

      final existingDoc = await _dataSource.getCustomerById(validId);
      if (existingDoc == null) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.notFound,
          'Customer document not found.',
        );
      }
      if (existingDoc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Cannot update another owner\'s customer document.',
        );
      }

      final existingModel = CustomerModel.fromMap(existingDoc);
      final updatedModel = existingModel.copyWith(
        name: validName,
        phone: normalizedPhone,
      );

      await _dataSource.updateCustomer(validId, <String, dynamic>{
        'name': updatedModel.name,
        'phone': updatedModel.phone,
      });

      return updatedModel;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengarsipkan pelanggan (`is_archived = true`) tanpa menghapus dokumen
  /// dari Firestore agar riwayat transaksi tetap terjaga.
  Future<void> archiveCustomer(String customerId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(customerId, 'customerId');

      final existingDoc = await _dataSource.getCustomerById(validId);
      if (existingDoc == null) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.notFound,
          'Customer document not found.',
        );
      }
      if (existingDoc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Cannot archive another owner\'s customer document.',
        );
      }

      await _dataSource.archiveCustomer(validId);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Memulihkan pelanggan terarsip (`is_archived = false`) tanpa mengubah
  /// field lain maupun membuat dokumen baru.
  Future<CustomerModel> restoreCustomer(String customerId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(customerId, 'customerId');

      final existingDoc = await _dataSource.getCustomerById(validId);
      if (existingDoc == null) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.notFound,
          'Customer document not found.',
        );
      }
      if (existingDoc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Cannot restore another owner\'s customer document.',
        );
      }
      if (existingDoc['is_archived'] != true) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Customer is already active.',
        );
      }

      await _dataSource.restoreCustomer(validId);
      return CustomerModel.fromMap(existingDoc);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Menghapus dokumen pelanggan yang sudah diarsipkan secara permanen dari
  /// Firestore tanpa menyentuh koleksi lain.
  Future<void> deleteCustomer(String customerId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(customerId, 'customerId');

      final existingDoc = await _dataSource.getCustomerById(validId);
      if (existingDoc == null) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.notFound,
          'Customer document not found.',
        );
      }
      if (existingDoc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Cannot delete another owner\'s customer document.',
        );
      }
      if (existingDoc['is_archived'] != true) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Only archived customers can be permanently deleted.',
        );
      }

      await _dataSource.deleteCustomer(validId);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  // --- OPERASI FIRESTORE TRANSAKSI UTANG (DEBTS) ---

  void _validateDebtDates(DateTime transactionDate, DateTime dueDate) {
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

  int _requirePositiveAmount(int amount, String fieldName) {
    if (amount <= 0) {
      throw FirestoreServiceException(
        FirestoreErrorCode.invalidData,
        'Field "$fieldName" must be greater than zero.',
      );
    }
    return amount;
  }

  Future<Map<String, dynamic>> _requireOwnedDebtDoc(
    String uid,
    String debtId,
  ) async {
    final validId = _requireNonEmpty(debtId, 'debtId');
    final existingDoc = await _debtDataSource.getDebtById(validId);
    if (existingDoc == null) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.notFound,
        'Debt document not found.',
      );
    }
    if (existingDoc['user_id'] != uid) {
      throw const FirestoreServiceException(
        FirestoreErrorCode.unauthorized,
        'Cannot access another owner\'s debt document.',
      );
    }
    return existingDoc;
  }

  /// Mencatat transaksi utang baru pada koleksi `debts` dengan `is_archived: false`.
  Future<DebtModel> createDebt({
    required String customerId,
    required String description,
    required int totalAmount,
    required DateTime transactionDate,
    required DateTime dueDate,
    int paidAmount = 0,
    String? debtId,
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validCustomerId = _requireNonEmpty(customerId, 'customerId');
      final validDescription = _requireNonEmpty(description, 'description');
      final validTotal = _requirePositiveAmount(totalAmount, 'total_amount');
      if (paidAmount < 0 || paidAmount > validTotal) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Field "paid_amount" must be between 0 and total_amount.',
        );
      }
      _validateDebtDates(transactionDate, dueDate);

      final targetId = (debtId != null && debtId.trim().isNotEmpty)
          ? debtId.trim()
          : _idGenerator();

      final debt = DebtModel(
        id: targetId,
        userId: uid,
        customerId: validCustomerId,
        description: validDescription,
        totalAmount: validTotal,
        paidAmount: paidAmount,
        transactionDate: transactionDate,
        dueDate: dueDate,
        isArchived: false,
        syncStatus: SyncStatus.synced,
      );

      await _debtDataSource.createDebt(targetId, debt.toFirestoreMap());
      return debt;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil seluruh transaksi utang aktif milik pemilik yang sedang login.
  Future<List<DebtModel>> getActiveDebts() async {
    try {
      final uid = _requireAuthenticatedUid();
      final docs = await _debtDataSource.getActiveDebts(uid);
      final debts = <DebtModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Debt document does not belong to the authenticated owner.',
          );
        }
        if (doc['is_archived'] == true) continue;
        debts.add(DebtModel.fromMap(doc));
      }
      return debts;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil seluruh transaksi utang terarsip milik pemilik yang sedang login.
  Future<List<DebtModel>> getArchivedDebts() async {
    try {
      final uid = _requireAuthenticatedUid();
      final docs = await _debtDataSource.getArchivedDebts(uid);
      final debts = <DebtModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Debt document does not belong to the authenticated owner.',
          );
        }
        if (doc['is_archived'] != true) continue;
        debts.add(DebtModel.fromMap(doc));
      }
      return debts;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil transaksi utang berdasarkan ID dokumen setelah memeriksa kepemilikan.
  Future<DebtModel?> getDebtById(String debtId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validId = _requireNonEmpty(debtId, 'debtId');
      final doc = await _debtDataSource.getDebtById(validId);
      if (doc == null) return null;
      if (doc['user_id'] != uid) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.unauthorized,
          'Debt document does not belong to the authenticated owner.',
        );
      }
      return DebtModel.fromMap(doc);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Memperbarui data transaksi utang milik pemilik yang sedang login.
  Future<DebtModel> updateDebt({
    required String debtId,
    required String customerId,
    required String description,
    required int totalAmount,
    required DateTime transactionDate,
    required DateTime dueDate,
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final existingDoc = await _requireOwnedDebtDoc(uid, debtId);
      final existingModel = DebtModel.fromMap(existingDoc);

      final validCustomerId = _requireNonEmpty(customerId, 'customerId');
      final validDescription = _requireNonEmpty(description, 'description');
      final validTotal = _requirePositiveAmount(totalAmount, 'total_amount');
      if (validTotal < existingModel.paidAmount) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Total utang tidak boleh lebih kecil dari pembayaran yang sudah masuk.',
        );
      }
      _validateDebtDates(transactionDate, dueDate);

      final updatedModel = existingModel.copyWith(
        customerId: validCustomerId,
        description: validDescription,
        totalAmount: validTotal,
        transactionDate: transactionDate,
        dueDate: dueDate,
        syncStatus: SyncStatus.synced,
      );

      await _debtDataSource.updateDebt(existingModel.id, <String, dynamic>{
        'customer_id': updatedModel.customerId,
        'description': updatedModel.description,
        'total_amount': updatedModel.totalAmount,
        'transaction_date': updatedModel.transactionDate.toIso8601String(),
        'due_date': updatedModel.dueDate.toIso8601String(),
      });

      return updatedModel;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengarsipkan transaksi utang (soft delete).
  Future<void> archiveDebt(String debtId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final existingDoc = await _requireOwnedDebtDoc(uid, debtId);
      await _debtDataSource.archiveDebt(existingDoc['id'] as String);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Memulihkan transaksi utang terarsip ke daftar aktif.
  Future<DebtModel> restoreDebt(String debtId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final existingDoc = await _requireOwnedDebtDoc(uid, debtId);
      if (existingDoc['is_archived'] != true) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Debt is already active.',
        );
      }
      final id = existingDoc['id'] as String;
      await _debtDataSource.restoreDebt(id);
      return DebtModel.fromMap(<String, dynamic>{
        ...existingDoc,
        'is_archived': false,
      });
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Menghapus permanen transaksi utang terarsip yang belum memiliki pembayaran
  /// (sesuai BR-12).
  Future<void> deleteDebt(String debtId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final existingDoc = await _requireOwnedDebtDoc(uid, debtId);
      final model = DebtModel.fromMap(existingDoc);
      if (!model.isArchived) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Only archived debts can be permanently deleted.',
        );
      }
      if (model.hasPayments) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Riwayat transaksi yang sudah memiliki pembayaran tidak boleh dihapus permanen.',
        );
      }
      await _debtDataSource.deleteDebt(model.id);
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  // --- OPERASI FIRESTORE PEMBAYARAN (PAYMENTS) ---

  /// Mencatat pembayaran cicilan atau pelunasan secara atomik di Firestore:
  /// membuat dokumen pada koleksi `payments` sekaligus memperbarui `paid_amount`
  /// pada dokumen utang terkait (BR-06, BR-07, BR-08, BR-09).
  Future<PaymentModel> recordPayment({
    required String debtId,
    required int amount,
    required DateTime paymentDate,
    String? paymentId,
    int? targetPaidAmount,
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validDebtId = _requireNonEmpty(debtId, 'debtId');
      final validAmount = _requirePositiveAmount(amount, 'amount');

      final targetId = (paymentId != null && paymentId.trim().isNotEmpty)
          ? paymentId.trim()
          : _idGenerator();

      // Idempoten saat retry sinkronisasi: jika dokumen pembayaran sudah ada,
      // pastikan pemilik dan seluruh data pembayaran identik; tolak jika konflik.
      if (paymentId != null && paymentId.trim().isNotEmpty) {
        final existingPayment = await _paymentDataSource.getPaymentById(targetId);
        if (existingPayment != null) {
          if (existingPayment['user_id'] != uid) {
            throw const FirestoreServiceException(
              FirestoreErrorCode.unauthorized,
              'Payment document does not belong to the authenticated owner.',
            );
          }
          final existingModel = PaymentModel.fromMap(existingPayment);
          if (existingModel.debtId != validDebtId ||
              existingModel.amount != validAmount ||
              !existingModel.paymentDate.isAtSameMomentAs(paymentDate)) {
            throw const FirestoreServiceException(
              FirestoreErrorCode.invalidData,
              'ID pembayaran sudah digunakan dengan data yang berbeda.',
            );
          }
          return existingModel;
        }
      }

      final debtDoc = await _requireOwnedDebtDoc(uid, validDebtId);
      final debt = DebtModel.fromMap(debtDoc);

      if (debt.isArchived) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Transaksi utang yang diarsipkan tidak dapat menerima pembayaran.',
        );
      }
      if (debt.isPaidOff) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Transaksi sudah lunas dan tidak dapat menerima pembayaran tambahan.',
        );
      }
      if (validAmount > debt.remainingAmount) {
        throw const FirestoreServiceException(
          FirestoreErrorCode.invalidData,
          'Nominal pembayaran tidak boleh melebihi sisa utang.',
        );
      }
      final nextPaidAmount = debt.paidAmount + validAmount;

      final payment = PaymentModel(
        id: targetId,
        userId: uid,
        debtId: debt.id,
        amount: validAmount,
        paymentDate: paymentDate,
        syncStatus: SyncStatus.synced,
      );

      await _paymentDataSource.createPaymentAndUpdateDebt(
        paymentId: targetId,
        paymentData: payment.toFirestoreMap(),
        debtId: debt.id,
        newPaidAmount: nextPaidAmount,
      );

      return payment;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil riwayat pembayaran untuk satu transaksi utang milik pemilik
  /// yang sedang login, diurutkan dari tanggal terbaru.
  Future<List<PaymentModel>> getPaymentsByDebt(String debtId) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validDebtId = _requireNonEmpty(debtId, 'debtId');
      final docs = await _paymentDataSource.getPaymentsByDebt(uid, validDebtId);

      final payments = <PaymentModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Payment document does not belong to the authenticated owner.',
          );
        }
        payments.add(PaymentModel.fromMap(doc));
      }
      payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
      return payments;
    } catch (e) {
      _rethrowMapped(e);
    }
  }

  /// Mengambil seluruh riwayat pembayaran milik pemilik yang sedang login.
  Future<List<PaymentModel>> getAllPayments() async {
    try {
      final uid = _requireAuthenticatedUid();
      final docs = await _paymentDataSource.getAllPayments(uid);

      final payments = <PaymentModel>[];
      for (final doc in docs) {
        if (doc['user_id'] != uid) {
          throw const FirestoreServiceException(
            FirestoreErrorCode.unauthorized,
            'Payment document does not belong to the authenticated owner.',
          );
        }
        payments.add(PaymentModel.fromMap(doc));
      }
      payments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
      return payments;
    } catch (e) {
      _rethrowMapped(e);
    }
  }
}
