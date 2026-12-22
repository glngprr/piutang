import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/views/debts/debt_detail_view.dart';
import 'package:piutang/views/debts/debt_form_view.dart';
import 'package:piutang/views/debts/debt_list_view.dart';

// Memakai fake in-memory sederhana agar widget & controller teruji tanpa Firebase asli.
class _MemLocalDs implements LocalDatabaseDataSource {
  final Map<String, Map<String, dynamic>> customers = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> debts = <String, Map<String, dynamic>>{};
  final Map<String, Map<String, dynamic>> payments = <String, Map<String, dynamic>>{};

  @override
  Future<void> deleteCustomerRow(String customerId) async =>
      customers.remove(customerId);

  @override
  Future<void> deleteDebtRow(String debtId) async => debts.remove(debtId);

  @override
  Future<List<Map<String, dynamic>>> getAllCustomers(String userId) async =>
      customers.values
          .where((r) => r['user_id'] == userId)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async =>
      customers[customerId];

  @override
  Future<List<Map<String, dynamic>>> getCustomers(
    String userId, {
    required bool isArchived,
  }) async {
    final target = isArchived ? 1 : 0;
    return customers.values
        .where((r) => r['user_id'] == userId && r['is_archived'] == target)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async =>
      debts[debtId];

  @override
  Future<List<Map<String, dynamic>>> getDebts(
    String userId, {
    required bool isArchived,
  }) async {
    final target = isArchived ? 1 : 0;
    return debts.values
        .where(
          (r) =>
              r['user_id'] == userId &&
              r['is_archived'] == target &&
              r['sync_status'] != SyncStatus.pendingDelete,
        )
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async =>
      debts.values
          .where((r) => r['user_id'] == userId && r['customer_id'] == customerId)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getPendingCustomers(String userId) async =>
      customers.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getPendingDebts(String userId) async =>
      debts.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .toList();

  @override
  Future<void> replaceSyncedCustomers(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    for (final row in remoteRows) {
      customers[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<void> replaceSyncedDebts(
    String userId,
    List<Map<String, dynamic>> remoteRows, {
    required bool isArchived,
  }) async {
    for (final row in remoteRows) {
      debts[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<void> updateCustomerSyncStatus(String customerId, String syncStatus) async {
    customers[customerId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> updateDebtSyncStatus(String debtId, String syncStatus) async {
    debts[debtId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> upsertCustomer(Map<String, dynamic> row) async {
    customers[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<void> upsertDebt(Map<String, dynamic> row) async {
    debts[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<void> upsertPayment(Map<String, dynamic> row) async {
    payments[row['id'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> getPaymentsByDebt(
    String userId,
    String debtId,
  ) async =>
      payments.values
          .where((r) => r['user_id'] == userId && r['debt_id'] == debtId)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getAllPayments(String userId) async =>
      payments.values
          .where((r) => r['user_id'] == userId)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async =>
      payments[paymentId];

  @override
  Future<List<Map<String, dynamic>>> getPendingPayments(String userId) async =>
      payments.values
          .where((r) => r['user_id'] == userId && r['sync_status'] != SyncStatus.synced)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<void> updatePaymentSyncStatus(String paymentId, String syncStatus) async {
    payments[paymentId]?['sync_status'] = syncStatus;
  }

  @override
  Future<void> deletePaymentRow(String paymentId) async => payments.remove(paymentId);

  @override
  Future<void> replaceSyncedPaymentsByDebt(
    String userId,
    String debtId,
    List<Map<String, dynamic>> remoteRows,
  ) async {
    for (final row in remoteRows) {
      payments[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<void> saveDebtAndPayment(
    Map<String, dynamic> debtRow,
    Map<String, dynamic> paymentRow,
  ) async {
    debts[debtRow['id'] as String] = Map<String, dynamic>.from(debtRow);
    payments[paymentRow['id'] as String] = Map<String, dynamic>.from(paymentRow);
  }

  @override
  Future<void> rollbackPaymentAndRestoreDebt({
    required String paymentId,
    required String debtId,
    Map<String, dynamic>? previousDebtRow,
  }) async {
    payments.remove(paymentId);
    if (previousDebtRow != null) {
      debts[debtId] = Map<String, dynamic>.from(previousDebtRow);
    } else {
      debts.remove(debtId);
    }
  }

  @override
  Future<int> getPendingPaymentsSumForDebt(String debtId) async {
    int sum = 0;
    for (final row in payments.values) {
      if (row['debt_id'] == debtId && row['sync_status'] != SyncStatus.synced) {
        sum += row['amount'] as int;
      }
    }
    return sum;
  }
}

class _MemCustomerRemote implements CustomerDataSource {
  final Map<String, Map<String, dynamic>> storage = <String, Map<String, dynamic>>{};

  @override
  Future<void> archiveCustomer(String customerId) async {
    storage[customerId]?['is_archived'] = true;
  }

  @override
  Future<void> createCustomer(String customerId, Map<String, dynamic> data) async {
    storage[customerId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> deleteCustomer(String customerId) async => storage.remove(customerId);

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async =>
      storage.values
          .where((d) => d['user_id'] == userId && d['is_archived'] == false)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async =>
      storage.values
          .where((d) => d['user_id'] == userId && d['is_archived'] == true)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async =>
      storage[customerId];

  @override
  Future<void> restoreCustomer(String customerId) async {
    storage[customerId]?['is_archived'] = false;
  }

  @override
  Future<void> updateCustomer(String customerId, Map<String, dynamic> data) async {
    final existing = storage[customerId];
    if (existing != null) storage[customerId] = {...existing, ...data};
  }
}

class _MemDebtRemote implements DebtDataSource {
  final Map<String, Map<String, dynamic>> storage = <String, Map<String, dynamic>>{};

  @override
  Future<void> archiveDebt(String debtId) async {
    storage[debtId]?['is_archived'] = true;
  }

  @override
  Future<void> createDebt(String debtId, Map<String, dynamic> data) async {
    storage[debtId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> deleteDebt(String debtId) async => storage.remove(debtId);

  @override
  Future<List<Map<String, dynamic>>> getActiveDebts(String userId) async =>
      storage.values
          .where((d) => d['user_id'] == userId && d['is_archived'] == false)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<List<Map<String, dynamic>>> getArchivedDebts(String userId) async =>
      storage.values
          .where((d) => d['user_id'] == userId && d['is_archived'] == true)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<Map<String, dynamic>?> getDebtById(String debtId) async =>
      storage[debtId];

  @override
  Future<List<Map<String, dynamic>>> getDebtsByCustomer(
    String userId,
    String customerId,
  ) async =>
      storage.values
          .where((d) => d['user_id'] == userId && d['customer_id'] == customerId)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  Future<void> restoreDebt(String debtId) async {
    storage[debtId]?['is_archived'] = false;
  }

  @override
  Future<void> updateDebt(String debtId, Map<String, dynamic> data) async {
    final existing = storage[debtId];
    if (existing != null) storage[debtId] = {...existing, ...data};
  }
}

void main() {
  group('DebtController & UI Manajemen Utang', () {
    late _MemLocalDs localDs;
    late _MemCustomerRemote remoteCust;
    late _MemDebtRemote remoteDebt;
    late DatabaseService dbService;
    late FirestoreService firestoreService;
    late CustomerRepository customerRepo;
    late DebtRepository debtRepo;
    int seq = 0;

    setUp(() {
      Get.testMode = false;
      seq = 0;
      localDs = _MemLocalDs();
      remoteCust = _MemCustomerRemote();
      remoteDebt = _MemDebtRemote();
      dbService = DatabaseService(dataSource: localDs);
      firestoreService = FirestoreService(
        dataSource: remoteCust,
        debtDataSource: remoteDebt,
        currentUidProvider: () => 'owner-1',
        idGenerator: () => 'id-${++seq}',
      );
      customerRepo = CustomerRepository(
        databaseService: dbService,
        firestoreService: firestoreService,
      );
      debtRepo = DebtRepository(
        databaseService: dbService,
        firestoreService: firestoreService,
        customerRepository: customerRepo,
      );

      Get.put<DatabaseService>(dbService, permanent: true);
      Get.put<FirestoreService>(firestoreService, permanent: true);
      Get.put<CustomerRepository>(customerRepo, permanent: true);
      Get.put<DebtRepository>(debtRepo, permanent: true);
    });

    tearDown(() {
      Get.reset();
    });

    test('validasi nominal dan tanggal jatuh tempo bekerja sesuai aturan bisnis', () {
      expect(DebtController.validateTotalAmount(''), isNotNull);
      expect(DebtController.validateTotalAmount('0'), isNotNull);
      expect(DebtController.validateTotalAmount('-5000'), isNotNull);
      expect(DebtController.validateTotalAmount('75000'), isNull);
      expect(DebtController.formatRupiah(125000), 'Rp125.000');

      final tx = DateTime(2026, 12, 17);
      expect(
        DebtController.validateDueDate(tx, DateTime(2026, 12, 16)),
        isNotNull,
      );
      expect(
        DebtController.validateDueDate(tx, DateTime(2026, 12, 17)),
        isNull,
      );
    });

    testWidgets(
      'alur UI utang: empty state -> tambah utang -> daftar -> detail -> edit -> arsip',
      (tester) async {
        await customerRepo.createCustomer(name: 'Pak Andi', phone: '0812999888');

        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.debts,
            getPages: AppPages.pages,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DebtListView), findsOneWidget);
        expect(find.text('Belum ada catatan utang'), findsOneWidget);

        // Buka form Catat Utang
        await tester.tap(find.text('Catat Utang').first);
        await tester.pumpAndSettle();
        expect(find.byType(DebtFormView), findsOneWidget);

        // Pilih pelanggan Pak Andi
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pak Andi').last);
        await tester.pumpAndSettle();

        // Isi deskripsi dan nominal
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Beras 5kg + Telur');
        await tester.enterText(fields.at(1), '95000');
        await tester.tap(find.text('Simpan Transaksi'));
        await tester.pumpAndSettle();

        // Kembali ke DebtListView dan transaksi baru tampil
        expect(find.byType(DebtListView), findsOneWidget);
        expect(find.text('Pak Andi'), findsOneWidget);
        expect(find.text('Beras 5kg + Telur'), findsOneWidget);
        expect(find.text('Rp95.000'), findsWidgets);

        // Tunggu snackbar hilang sebelum mengetuk tombol di bagian bawah layar
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Ketuk item untuk membuka DebtDetailView
        await tester.tap(find.text('Beras 5kg + Telur'));
        await tester.pumpAndSettle();
        expect(find.byType(DebtDetailView), findsOneWidget);
        expect(find.text('Rp95.000'), findsOneWidget);

        // Buka Edit dari Detail
        final editButton = find.text('Ubah Utang');
        await tester.ensureVisible(editButton);
        await tester.pumpAndSettle();
        await tester.tap(editButton);
        await tester.pumpAndSettle();
        expect(find.byType(DebtFormView), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).at(1), '120000');
        final saveEditButton = find.text('Simpan Perubahan');
        await tester.ensureVisible(saveEditButton);
        await tester.pumpAndSettle();
        await tester.tap(saveEditButton);
        await tester.pumpAndSettle();

        expect(find.byType(DebtDetailView), findsOneWidget);
        expect(find.text('Rp120.000'), findsOneWidget);

        // Tunggu snackbar edit hilang sebelum mengetuk Arsipkan
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // Arsipkan transaksi dengan konfirmasi
        final archiveButton = find.text('Arsipkan');
        await tester.ensureVisible(archiveButton);
        await tester.pumpAndSettle();
        await tester.tap(archiveButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Arsipkan').last);
        await tester.pumpAndSettle();

        expect(find.byType(DebtListView), findsOneWidget);
        expect(find.text('Belum ada catatan utang'), findsOneWidget);

        // Tunggu snackbar arsip selesai agar tidak menyisakan timer aktif.
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      },
    );
  });
}
