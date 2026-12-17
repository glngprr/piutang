import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/services/firestore_service.dart';

class _FakeCustomerDataSource implements CustomerDataSource {
  final Map<String, Map<String, dynamic>> storage = <String, Map<String, dynamic>>{};
  FirebaseException? nextError;

  void _throwIfConfigured() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _throwIfConfigured();
    storage[customerId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    _throwIfConfigured();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == false,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    _throwIfConfigured();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == true,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    _throwIfConfigured();
    final doc = storage[customerId];
    return doc == null ? null : Map<String, dynamic>.from(doc);
  }

  @override
  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _throwIfConfigured();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, ...data};
  }

  @override
  Future<void> archiveCustomer(String customerId) async {
    _throwIfConfigured();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': true};
  }

  @override
  Future<void> restoreCustomer(String customerId) async {
    _throwIfConfigured();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': false};
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    _throwIfConfigured();
    deletedIds.add(customerId);
    storage.remove(customerId);
  }

  final List<String> deletedIds = <String>[];
}

void main() {
  group('FirestoreService', () {
    late _FakeCustomerDataSource fakeDataSource;
    String? currentUid;
    int idSequence = 0;
    late FirestoreService service;

    setUp(() {
      fakeDataSource = _FakeCustomerDataSource();
      currentUid = 'owner-1';
      idSequence = 0;
      service = FirestoreService(
        dataSource: fakeDataSource,
        currentUidProvider: () => currentUid,
        idGenerator: () => 'cust-${++idSequence}',
      );
    });

    test('createCustomer menyimpan dokumen dengan UID pemilik dan is_archived false',
        () async {
      final created = await service.createCustomer(
        name: '  Budi Santoso  ',
        phone: ' 081234567890 ',
      );

      expect(created.id, 'cust-1');
      expect(created.userId, 'owner-1');
      expect(created.name, 'Budi Santoso');
      expect(created.phone, '081234567890');

      final stored = fakeDataSource.storage['cust-1'];
      expect(stored, isNotNull);
      expect(stored!['id'], 'cust-1');
      expect(stored['user_id'], 'owner-1');
      expect(stored['name'], 'Budi Santoso');
      expect(stored['phone'], '081234567890');
      expect(stored['is_archived'], isFalse);
    });

    test('getActiveCustomers hanya mengembalikan pelanggan aktif milik pemilik',
        () async {
      await service.createCustomer(name: 'Aktif 1');
      await service.createCustomer(name: 'Aktif 2', phone: '08111');

      // Pelanggan terarsip milik owner-1
      fakeDataSource.storage['cust-archived'] = <String, dynamic>{
        'id': 'cust-archived',
        'user_id': 'owner-1',
        'name': 'Arsip',
        'phone': null,
        'is_archived': true,
      };

      // Pelanggan aktif milik pemilik lain
      fakeDataSource.storage['cust-other'] = <String, dynamic>{
        'id': 'cust-other',
        'user_id': 'owner-2',
        'name': 'Pemilik Lain',
        'phone': null,
        'is_archived': false,
      };

      final active = await service.getActiveCustomers();

      expect(active.length, 2);
      expect(active.map((c) => c.id), containsAll(<String>['cust-1', 'cust-2']));
      expect(active.map((c) => c.id), isNot(contains('cust-archived')));
      expect(active.map((c) => c.id), isNot(contains('cust-other')));
    });

    test('getCustomerById dapat mengambil pelanggan yang sudah diarsipkan',
        () async {
      fakeDataSource.storage['cust-archived'] = <String, dynamic>{
        'id': 'cust-archived',
        'user_id': 'owner-1',
        'name': 'Pelanggan Lama',
        'phone': null,
        'is_archived': true,
      };

      final customer = await service.getCustomerById('cust-archived');

      expect(customer, isNotNull);
      expect(customer!.id, 'cust-archived');
      expect(customer.name, 'Pelanggan Lama');
    });

    test('getCustomerById mengembalikan null jika dokumen tidak ditemukan',
        () async {
      final customer = await service.getCustomerById('tidak-ada');
      expect(customer, isNull);
    });

    test('getCustomerById menolak akses ke dokumen milik pemilik lain',
        () async {
      fakeDataSource.storage['cust-other'] = <String, dynamic>{
        'id': 'cust-other',
        'user_id': 'owner-2',
        'name': 'Pelanggan Orang',
        'phone': null,
        'is_archived': false,
      };

      await expectLater(
        service.getCustomerById('cust-other'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthorized,
          ),
        ),
      );
    });

    test('updateCustomer memperbarui nama dan telepon tanpa mengubah kepemilikan atau arsip',
        () async {
      await service.createCustomer(name: 'Budi', phone: '08123');

      final updated = await service.updateCustomer(
        customerId: 'cust-1',
        name: 'Budi Wijaya',
        phone: null,
      );

      expect(updated.id, 'cust-1');
      expect(updated.userId, 'owner-1');
      expect(updated.name, 'Budi Wijaya');
      expect(updated.phone, isNull);

      final stored = fakeDataSource.storage['cust-1']!;
      expect(stored['user_id'], 'owner-1');
      expect(stored['is_archived'], isFalse);
      expect(stored['name'], 'Budi Wijaya');
      expect(stored['phone'], isNull);
    });

    test('archiveCustomer menandai is_archived true tanpa menghapus dokumen',
        () async {
      await service.createCustomer(name: 'Siti', phone: '08999');

      await service.archiveCustomer('cust-1');

      final stored = fakeDataSource.storage['cust-1'];
      expect(stored, isNotNull);
      expect(stored!['id'], 'cust-1');
      expect(stored['user_id'], 'owner-1');
      expect(stored['name'], 'Siti');
      expect(stored['phone'], '08999');
      expect(stored['is_archived'], isTrue);

      final active = await service.getActiveCustomers();
      expect(active, isEmpty);
    });

    test('menolak seluruh operasi ketika tidak ada pemilik yang login',
        () async {
      currentUid = null;

      await expectLater(
        service.createCustomer(name: 'Budi'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
      await expectLater(
        service.getActiveCustomers(),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
      await expectLater(
        service.getCustomerById('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
      await expectLater(
        service.updateCustomer(customerId: 'cust-1', name: 'Baru'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
      await expectLater(
        service.archiveCustomer('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
    });

    test('memetakan FirebaseException permission-denied dan unavailable',
        () async {
      fakeDataSource.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      );

      await expectLater(
        service.getActiveCustomers(),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.permissionDenied,
          ),
        ),
      );

      fakeDataSource.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Service unavailable.',
      );

      await expectLater(
        service.getActiveCustomers(),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unavailable,
          ),
        ),
      );
    });

    test('generateClientId menghasilkan ID berformat UUID v4 yang unik', () {
      final id1 = FirestoreService.generateClientId();
      final id2 = FirestoreService.generateClientId();
      final uuidV4Pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );

      expect(id1, matches(uuidV4Pattern));
      expect(id2, matches(uuidV4Pattern));
      expect(id1, isNot(equals(id2)));
    });

    test('restoreCustomer memulihkan pelanggan terarsip tanpa mengubah field lain',
        () async {
      fakeDataSource.storage['cust-archived'] = <String, dynamic>{
        'id': 'cust-archived',
        'user_id': 'owner-1',
        'name': 'Siti',
        'phone': '08999',
        'is_archived': true,
      };

      final restored = await service.restoreCustomer('cust-archived');

      expect(restored.id, 'cust-archived');
      expect(restored.userId, 'owner-1');
      expect(restored.name, 'Siti');
      expect(restored.phone, '08999');

      final stored = fakeDataSource.storage['cust-archived']!;
      expect(stored['is_archived'], isFalse);
      expect(stored['id'], 'cust-archived');
      expect(stored['user_id'], 'owner-1');
      expect(stored['name'], 'Siti');
      expect(stored['phone'], '08999');
    });

    test('restoreCustomer menolak pelanggan yang tidak ditemukan', () async {
      await expectLater(
        service.restoreCustomer('tidak-ada'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.notFound,
          ),
        ),
      );
    });

    test('restoreCustomer menolak pelanggan milik pemilik lain', () async {
      fakeDataSource.storage['cust-other'] = <String, dynamic>{
        'id': 'cust-other',
        'user_id': 'owner-2',
        'name': 'Orang Lain',
        'phone': null,
        'is_archived': true,
      };

      await expectLater(
        service.restoreCustomer('cust-other'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthorized,
          ),
        ),
      );
    });

    test('restoreCustomer menolak pelanggan yang sudah aktif', () async {
      await service.createCustomer(name: 'Aktif');

      await expectLater(
        service.restoreCustomer('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.invalidData,
          ),
        ),
      );
    });

    test('restoreCustomer menolak ketika tidak ada pemilik yang login',
        () async {
      currentUid = null;

      await expectLater(
        service.restoreCustomer('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
    });

    test('deleteCustomer menghapus permanen pelanggan terarsip milik pemilik',
        () async {
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Pelanggan Arsip',
        'phone': '08999',
        'is_archived': true,
      };

      await service.deleteCustomer('cust-arch');

      expect(fakeDataSource.deletedIds, <String>['cust-arch']);
      expect(fakeDataSource.storage.containsKey('cust-arch'), isFalse);
    });

    test('deleteCustomer menolak pelanggan yang tidak ditemukan', () async {
      await expectLater(
        service.deleteCustomer('tidak-ada'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.notFound,
          ),
        ),
      );
    });

    test('deleteCustomer menolak pelanggan milik pemilik lain', () async {
      fakeDataSource.storage['cust-other'] = <String, dynamic>{
        'id': 'cust-other',
        'user_id': 'owner-2',
        'name': 'Orang Lain',
        'phone': null,
        'is_archived': true,
      };

      await expectLater(
        service.deleteCustomer('cust-other'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthorized,
          ),
        ),
      );
    });

    test('deleteCustomer menolak pelanggan yang masih aktif', () async {
      await service.createCustomer(name: 'Aktif');

      await expectLater(
        service.deleteCustomer('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.invalidData,
          ),
        ),
      );
      expect(fakeDataSource.storage.containsKey('cust-1'), isTrue);
    });

    test('deleteCustomer menolak ketika tidak ada pemilik yang login',
        () async {
      currentUid = null;

      await expectLater(
        service.deleteCustomer('cust-1'),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            FirestoreErrorCode.unauthenticated,
          ),
        ),
      );
    });
  });
}
