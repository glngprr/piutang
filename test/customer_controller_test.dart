import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/bindings/customer_binding.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/services/firestore_service.dart';

class _FakeCustomerDataSource implements CustomerDataSource {
  final Map<String, Map<String, dynamic>> storage =
      <String, Map<String, dynamic>>{};
  FirebaseException? nextError;
  Completer<void>? pendingGate;
  int createCalls = 0;

  Future<void> _waitAndMaybeThrow() async {
    final gate = pendingGate;
    if (gate != null) {
      await gate.future;
    }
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
    createCalls++;
    await _waitAndMaybeThrow();
    storage[customerId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    await _waitAndMaybeThrow();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == false,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    await _waitAndMaybeThrow();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == true,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    await _waitAndMaybeThrow();
    final doc = storage[customerId];
    return doc == null ? null : Map<String, dynamic>.from(doc);
  }

  @override
  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    await _waitAndMaybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, ...data};
  }

  @override
  Future<void> archiveCustomer(String customerId) async {
    await _waitAndMaybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': true};
  }

  @override
  Future<void> restoreCustomer(String customerId) async {
    await _waitAndMaybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': false};
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    await _waitAndMaybeThrow();
    storage.remove(customerId);
  }
}

void main() {
  group('CustomerController', () {
    late _FakeCustomerDataSource fakeDataSource;
    late FirestoreService firestoreService;
    late CustomerController controller;
    int idSequence = 0;

    setUp(() {
      Get.testMode = true;
      fakeDataSource = _FakeCustomerDataSource();
      idSequence = 0;
      firestoreService = FirestoreService(
        dataSource: fakeDataSource,
        currentUidProvider: () => 'owner-1',
        idGenerator: () => 'cust-${++idSequence}',
      );
      controller = CustomerController(firestoreService);
    });

    tearDown(Get.reset);

    test('state awal controller kosong dan tidak sedang loading/saving', () {
      expect(controller.customers, isEmpty);
      expect(controller.isLoading.value, isFalse);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, isNull);
    });

    test('fetchCustomers berhasil memuat pelanggan aktif ke reactive list',
        () async {
      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Budi',
        'phone': '08123',
        'is_archived': false,
      };
      fakeDataSource.storage['cust-archived'] = <String, dynamic>{
        'id': 'cust-archived',
        'user_id': 'owner-1',
        'name': 'Arsip',
        'phone': null,
        'is_archived': true,
      };

      await controller.fetchCustomers();

      expect(controller.isLoading.value, isFalse);
      expect(controller.errorMessage.value, isNull);
      expect(controller.customers.length, 1);
      expect(controller.customers.first.id, 'cust-1');
      expect(controller.customers.first.name, 'Budi');
    });

    test('fetchCustomers mengisi errorMessage saat Firestore gagal', () async {
      fakeDataSource.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Network down',
      );

      await controller.fetchCustomers();

      expect(controller.isLoading.value, isFalse);
      expect(controller.customers, isEmpty);
      expect(controller.errorMessage.value, contains('Koneksi'));
    });

    test('addCustomer berhasil menambahkan pelanggan dan menormalkan phone kosong',
        () async {
      final success = await controller.addCustomer(
        name: '  Siti Aminah  ',
        phone: '   ',
      );

      expect(success, isTrue);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, isNull);
      expect(controller.customers.length, 1);
      expect(controller.customers.first.name, 'Siti Aminah');
      expect(controller.customers.first.phone, isNull);
    });

    test('addCustomer menolak nama pelanggan kosong tanpa memanggil service',
        () async {
      final success = await controller.addCustomer(
        name: '   ',
        phone: '081234',
      );

      expect(success, isFalse);
      expect(controller.errorMessage.value, 'Nama pelanggan wajib diisi.');
      expect(controller.customers, isEmpty);
      expect(fakeDataSource.createCalls, 0);
    });

    test('addCustomer mencegah pengiriman ganda saat isSaving true', () async {
      final gate = Completer<void>();
      fakeDataSource.pendingGate = gate;

      final firstCall = controller.addCustomer(name: 'Budi');
      expect(controller.isSaving.value, isTrue);

      final secondCallResult = await controller.addCustomer(name: 'Agus');
      expect(secondCallResult, isFalse);
      expect(fakeDataSource.createCalls, 1);

      gate.complete();
      final firstCallResult = await firstCall;
      expect(firstCallResult, isTrue);
      expect(controller.customers.length, 1);
      expect(controller.isSaving.value, isFalse);
    });

    test('updateCustomer memperbarui data di reactive list dan menjaga id/userId',
        () async {
      await controller.addCustomer(name: 'Budi', phone: '08111');
      final created = controller.customers.first;

      final success = await controller.updateCustomer(
        customerId: created.id,
        name: 'Budi Wijaya',
        phone: '08222',
      );

      expect(success, isTrue);
      expect(controller.errorMessage.value, isNull);
      expect(controller.customers.length, 1);
      expect(controller.customers.first.id, created.id);
      expect(controller.customers.first.userId, created.userId);
      expect(controller.customers.first.name, 'Budi Wijaya');
      expect(controller.customers.first.phone, '08222');
    });

    test('archiveCustomer mengarsipkan di Firestore dan menghapus dari daftar aktif',
        () async {
      await controller.addCustomer(name: 'Budi', phone: '08111');
      final created = controller.customers.first;

      final success = await controller.archiveCustomer(created.id);

      expect(success, isTrue);
      expect(controller.customers, isEmpty);
      expect(fakeDataSource.storage[created.id]?['is_archived'], isTrue);
    });

    test('clearError menghapus pesan error aktif', () async {
      await controller.addCustomer(name: '');
      expect(controller.errorMessage.value, isNotNull);

      controller.clearError();
      expect(controller.errorMessage.value, isNull);
    });

    test('CustomerBinding mendaftarkan CustomerController memakai FirestoreService permanen',
        () {
      Get.put<FirestoreService>(firestoreService, permanent: true);

      CustomerBinding().dependencies();

      final boundController = Get.find<CustomerController>();
      expect(boundController, isA<CustomerController>());
    });

    test('fetchArchivedCustomers dan restoreCustomer memperbarui state lokal',
        () async {
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Pelanggan Arsip',
        'phone': '08555',
        'is_archived': true,
      };

      await controller.fetchArchivedCustomers();
      expect(controller.isLoadingArchived.value, isFalse);
      expect(controller.archivedCustomers.length, 1);

      final success = await controller.restoreCustomer('cust-arch');

      expect(success, isTrue);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, isNull);
      expect(controller.archivedCustomers, isEmpty);
      expect(controller.customers.length, 1);
      expect(controller.customers.first.id, 'cust-arch');
    });

    test('restoreCustomer menangani error service dan mereset isSaving',
        () async {
      final success = await controller.restoreCustomer('tidak-ada');

      expect(success, isFalse);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, 'Data pelanggan tidak ditemukan.');
    });

    test(
        'deleteCustomer menghapus pelanggan terarsip tanpa mengubah daftar aktif',
        () async {
      await controller.addCustomer(name: 'Aktif');
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Arsip',
        'phone': null,
        'is_archived': true,
      };
      await controller.fetchArchivedCustomers();
      expect(controller.archivedCustomers.length, 1);

      final success = await controller.deleteCustomer('cust-arch');

      expect(success, isTrue);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, isNull);
      expect(controller.archivedCustomers, isEmpty);
      expect(controller.customers.length, 1);
      expect(fakeDataSource.storage.containsKey('cust-arch'), isFalse);
    });

    test('deleteCustomer menangani error service dan mereset isSaving',
        () async {
      final success = await controller.deleteCustomer('tidak-ada');

      expect(success, isFalse);
      expect(controller.isSaving.value, isFalse);
      expect(controller.errorMessage.value, 'Data pelanggan tidak ditemukan.');
    });
  });
}
