import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/views/customers/archived_customer_list_view.dart';
import 'package:piutang/views/customers/customer_form_view.dart';
import 'package:piutang/views/customers/customer_list_view.dart';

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
  late _FakeCustomerDataSource fakeDataSource;
  late FirestoreService firestoreService;
  int idSequence = 0;

  setUp(() {
    Get.testMode = false;
    fakeDataSource = _FakeCustomerDataSource();
    idSequence = 0;
    firestoreService = FirestoreService(
      dataSource: fakeDataSource,
      currentUidProvider: () => 'owner-1',
      idGenerator: () => 'cust-${++idSequence}',
    );
    Get.put<FirestoreService>(firestoreService, permanent: true);
  });

  tearDown(Get.reset);

  Widget buildTestApp({required String initialRoute}) {
    return GetMaterialApp(
      initialRoute: initialRoute,
      getPages: <GetPage<dynamic>>[
        GetPage(
          name: '/test-home',
          page: () => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Get.toNamed(Routes.customers),
                child: const Text('Kelola Pelanggan'),
              ),
            ),
          ),
        ),
        ...AppPages.pages.where(
          (page) =>
              page.name == Routes.customers ||
              page.name == Routes.archivedCustomers ||
              page.name == Routes.customerForm,
        ),
      ],
    );
  }

  group('Customer UI & Routes', () {
    testWidgets('menampilkan loading state lalu daftar pelanggan aktif',
        (tester) async {
      final gate = Completer<void>();
      fakeDataSource.pendingGate = gate;
      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Budi Santoso',
        'phone': '081234567890',
        'is_archived': false,
      };
      fakeDataSource.storage['cust-2'] = <String, dynamic>{
        'id': 'cust-2',
        'user_id': 'owner-1',
        'name': 'Siti Aminah',
        'phone': null,
        'is_archived': false,
      };
      fakeDataSource.storage['cust-archived'] = <String, dynamic>{
        'id': 'cust-archived',
        'user_id': 'owner-1',
        'name': 'Pelanggan Arsip',
        'phone': null,
        'is_archived': true,
      };

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('081234567890'), findsOneWidget);
      expect(find.text('Siti Aminah'), findsOneWidget);
      expect(find.text('Tidak ada nomor telepon'), findsOneWidget);
      expect(find.text('Pelanggan Arsip'), findsNothing);
    });

    testWidgets('menampilkan empty state ketika belum ada pelanggan',
        (tester) async {
      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pelanggan'), findsOneWidget);
      expect(find.text('Tambah Pelanggan'), findsOneWidget);
    });

    testWidgets('menampilkan error state dan tombol Coba Lagi memuat ulang data',
        (tester) async {
      fakeDataSource.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Offline',
      );

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      expect(find.textContaining('Koneksi ke server gagal'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Agus',
        'phone': null,
        'is_archived': false,
      };

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Agus'), findsOneWidget);
    });

    testWidgets('form tambah pelanggan memvalidasi nama kosong',
        (tester) async {
      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customerForm));
      await tester.pumpAndSettle();

      expect(find.byType(CustomerFormView), findsOneWidget);

      await tester.tap(find.text('Simpan'));
      await tester.pump();

      expect(find.text('Nama pelanggan wajib diisi.'), findsOneWidget);
      expect(fakeDataSource.createCalls, 0);
    });

    testWidgets('form edit terisi data awal dan memperbarui pelanggan',
        (tester) async {
      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Budi',
        'phone': '08111',
        'is_archived': false,
      };

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ubah'));
      await tester.pumpAndSettle();

      expect(find.text('Ubah Pelanggan'), findsOneWidget);
      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('08111'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Budi Wijaya');
      await tester.enterText(fields.at(1), '08222');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      expect(find.byType(CustomerListView), findsOneWidget);
      expect(find.text('Budi Wijaya'), findsOneWidget);
      expect(find.text('08222'), findsOneWidget);
      expect(fakeDataSource.storage['cust-1']?['user_id'], 'owner-1');

      // Tunggu timer auto-dismiss Get.snackbar selesai sebelum test berakhir.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('dialog konfirmasi arsip memindahkan pelanggan dari daftar aktif',
        (tester) async {
      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Budi',
        'phone': '08111',
        'is_archived': false,
      };

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Arsipkan'));
      await tester.pumpAndSettle();

      expect(find.text('Arsipkan Pelanggan'), findsOneWidget);
      expect(find.textContaining('riwayat transaksinya tetap tersimpan'),
          findsOneWidget);
      expect(find.text('Arsipkan'), findsOneWidget);

      await tester.tap(find.text('Arsipkan'));
      await tester.pumpAndSettle();

      expect(find.text('Budi'), findsNothing);
      expect(find.text('Belum ada pelanggan'), findsOneWidget);
      expect(fakeDataSource.storage['cust-1']?['is_archived'], isTrue);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('integrasi route dan CustomerBinding mendaftarkan CustomerController',
        (tester) async {
      await tester.pumpWidget(buildTestApp(initialRoute: '/test-home'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kelola Pelanggan'));
      await tester.pumpAndSettle();

      expect(find.byType(CustomerListView), findsOneWidget);
      expect(Get.isRegistered<CustomerController>(), isTrue);
      expect(
        Get.find<CustomerController>().customers,
        isA<List<CustomerModel>>(),
      );
    });

    testWidgets('halaman arsip menampilkan empty state ketika arsip kosong',
        (tester) async {
      await tester
          .pumpWidget(buildTestApp(initialRoute: Routes.archivedCustomers));
      await tester.pumpAndSettle();

      expect(find.byType(ArchivedCustomerListView), findsOneWidget);
      expect(find.text('Belum ada pelanggan yang diarsipkan'), findsOneWidget);
    });

    testWidgets(
        'pulihkan pelanggan dari halaman arsip mengembalikan ke daftar aktif',
        (tester) async {
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Pak Joko',
        'phone': '08777',
        'is_archived': true,
      };

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      expect(find.text('Pak Joko'), findsNothing);

      await tester.tap(find.byTooltip('Arsip Pelanggan'));
      await tester.pumpAndSettle();

      expect(find.byType(ArchivedCustomerListView), findsOneWidget);
      expect(find.text('Pak Joko'), findsOneWidget);
      expect(find.text('08777'), findsOneWidget);

      await tester.tap(find.text('Pulihkan'));
      await tester.pumpAndSettle();

      expect(find.text('Pulihkan Pelanggan'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Pulihkan'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pelanggan yang diarsipkan'), findsOneWidget);
      expect(fakeDataSource.storage['cust-arch']?['is_archived'], isFalse);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(CustomerListView), findsOneWidget);
      expect(find.text('Pak Joko'), findsOneWidget);
    });

    testWidgets(
        'hapus permanen dari halaman arsip meminta konfirmasi, batal tidak menghapus, konfirmasi menghapus permanen',
        (tester) async {
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Pak Joko',
        'phone': '08777',
        'is_archived': true,
      };

      await tester
          .pumpWidget(buildTestApp(initialRoute: Routes.archivedCustomers));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Hapus Permanen'), findsOneWidget);

      // Batalkan konfirmasi hapus permanen.
      await tester.tap(find.byTooltip('Hapus Permanen'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus Permanen'), findsNWidgets(2));
      expect(
        find.textContaining('tidak dapat dipulihkan lagi'),
        findsOneWidget,
      );

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(find.text('Pak Joko'), findsOneWidget);
      expect(fakeDataSource.storage.containsKey('cust-arch'), isTrue);

      // Konfirmasi hapus permanen.
      await tester.tap(find.byTooltip('Hapus Permanen'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Hapus Permanen'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(find.text('Pak Joko'), findsNothing);
      expect(find.text('Belum ada pelanggan yang diarsipkan'), findsOneWidget);
      expect(fakeDataSource.storage.containsKey('cust-arch'), isFalse);
    });

    testWidgets(
        'hapus permanen gagal tetap menampilkan pelanggan dan pesan error',
        (tester) async {
      fakeDataSource.storage['cust-arch'] = <String, dynamic>{
        'id': 'cust-arch',
        'user_id': 'owner-1',
        'name': 'Pak Joko',
        'phone': '08777',
        'is_archived': true,
      };

      await tester
          .pumpWidget(buildTestApp(initialRoute: Routes.archivedCustomers));
      await tester.pumpAndSettle();

      fakeDataSource.nextError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Denied',
      );

      await tester.tap(find.byTooltip('Hapus Permanen'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Hapus Permanen'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pak Joko'), findsOneWidget);
      expect(find.text('Akses ke data pelanggan ditolak.'), findsOneWidget);
      expect(fakeDataSource.storage.containsKey('cust-arch'), isTrue);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('daftar pelanggan aktif tidak menampilkan aksi Hapus Permanen',
        (tester) async {
      fakeDataSource.storage['cust-1'] = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'owner-1',
        'name': 'Budi',
        'phone': '08111',
        'is_archived': false,
      };

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.customers));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Arsipkan'), findsOneWidget);
      expect(find.byTooltip('Hapus Permanen'), findsNothing);
    });
  });
}
