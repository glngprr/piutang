import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:piutang/models/customer_model.dart';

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
  _FirebaseCustomerDataSource(this._firestoreProvider);

  final FirebaseFirestore Function() _firestoreProvider;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestoreProvider().collection(FirestoreService.customersCollection);

  @override
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) {
    return _collection.doc(customerId).set(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    final snapshot = await _collection
        .where('user_id', isEqualTo: userId)
        .where('is_archived', isEqualTo: false)
        .get();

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
        .get();

    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] ??= doc.id;
      return data;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final doc = await _collection.doc(customerId).get();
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
    return _collection.doc(customerId).update(data);
  }

  @override
  Future<void> archiveCustomer(String customerId) {
    return _collection.doc(customerId).update(<String, dynamic>{
      'is_archived': true,
    });
  }

  @override
  Future<void> restoreCustomer(String customerId) {
    return _collection.doc(customerId).update(<String, dynamic>{
      'is_archived': false,
    });
  }

  @override
  Future<void> deleteCustomer(String customerId) {
    return _collection.doc(customerId).delete();
  }
}

/// Layanan akses data pelanggan di Cloud Firestore dengan isolasi per pemilik
/// (`user_id`) dan kebijakan arsip (soft delete).
class FirestoreService {
  FirestoreService({
    CustomerDataSource? dataSource,
    String? Function()? currentUidProvider,
    String Function()? idGenerator,
  })  : _dataSource = dataSource ??
            _FirebaseCustomerDataSource(() => FirebaseFirestore.instance),
        _currentUidProvider = currentUidProvider ??
            (() => FirebaseAuth.instance.currentUser?.uid),
        _idGenerator = idGenerator ?? generateClientId;

  static const String customersCollection = 'customers';

  final CustomerDataSource _dataSource;
  final String? Function() _currentUidProvider;
  final String Function() _idGenerator;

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
  }) async {
    try {
      final uid = _requireAuthenticatedUid();
      final validName = _requireNonEmpty(name, 'name');
      final normalizedPhone = _normalizeOptionalPhone(phone);
      final customerId = _idGenerator();

      final customer = CustomerModel(
        id: customerId,
        userId: uid,
        name: validName,
        phone: normalizedPhone,
      );

      final payload = customer.toMap()
        ..['is_archived'] = false;

      await _dataSource.createCustomer(customerId, payload);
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
}
