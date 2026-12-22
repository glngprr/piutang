import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/notification_service.dart';

class _FakeNotificationDriver implements LocalNotificationDriver {
  bool initialized = false;
  bool permissionGranted = true;
  final Map<int, Map<String, dynamic>> scheduled = <int, Map<String, dynamic>>{};
  final List<Map<String, dynamic>> shownImmediate = <Map<String, dynamic>>[];
  final List<int> cancelledIds = <int>[];
  bool cancelAllCalled = false;

  @override
  Future<void> initialize({void Function(String? payload)? onTap}) async {
    initialized = true;
  }

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    shownImmediate.add(<String, dynamic>{
      'id': id,
      'title': title,
      'body': body,
      'payload': payload,
    });
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    String? payload,
  }) async {
    scheduled[id] = <String, dynamic>{
      'title': title,
      'body': body,
      'scheduledAt': scheduledAt,
      'payload': payload,
    };
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    cancelledIds.add(id);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
    cancelAllCalled = true;
  }
}

void main() {
  group('NotificationService (Pengingat Jatuh Tempo & BR-10)', () {
    late _FakeNotificationDriver driver;
    late NotificationService service;
    final fixedNow = DateTime(2026, 12, 21, 9, 0);

    setUp(() {
      driver = _FakeNotificationDriver();
      service = NotificationService(
        driver: driver,
        clock: () => fixedNow,
      );
    });

    test('menjadwalkan pengingat untuk utang belum lunas dan membatalkan utang lunas/arsip (BR-10)',
        () async {
      final unpaidDebt = DebtModel(
        id: 'debt-unpaid',
        userId: 'owner-1',
        customerId: 'cust-1',
        description: 'Beras 5kg',
        totalAmount: 75000,
        paidAmount: 25000,
        transactionDate: DateTime(2026, 12, 15),
        dueDate: DateTime(2026, 12, 24),
      );

      final paidDebt = DebtModel(
        id: 'debt-paid',
        userId: 'owner-1',
        customerId: 'cust-2',
        description: 'Telur 1kg',
        totalAmount: 30000,
        paidAmount: 30000,
        transactionDate: DateTime(2026, 12, 10),
        dueDate: DateTime(2026, 12, 23),
      );

      final archivedDebt = DebtModel(
        id: 'debt-archived',
        userId: 'owner-1',
        customerId: 'cust-3',
        description: 'Kopi',
        totalAmount: 20000,
        paidAmount: 0,
        transactionDate: DateTime(2026, 12, 10),
        dueDate: DateTime(2026, 12, 25),
        isArchived: true,
      );

      final summary = await service.syncDebtReminders(
        <DebtModel>[unpaidDebt, paidDebt, archivedDebt],
        customerNameResolver: (id) => id == 'cust-1' ? 'Bu Sari' : 'Pelanggan',
      );

      expect(driver.initialized, isTrue);
      expect(summary.scheduledCount, 1);
      expect(summary.cancelledCount, 2);
      expect(service.scheduledDebtIds, <String>{'debt-unpaid'});

      final notifId = NotificationService.notificationIdForDebt('debt-unpaid');
      expect(driver.scheduled.containsKey(notifId), isTrue);
      expect(driver.scheduled[notifId]!['title'], contains('Bu Sari'));
      expect(driver.scheduled[notifId]!['body'], contains('Rp50.000'));
      expect(
        driver.scheduled[notifId]!['scheduledAt'],
        DateTime(2026, 12, 24, 8, 0),
      );

      // Ketika utang dilunasi, pengingat wajib dibatalkan (BR-10)
      final paidOffNow = unpaidDebt.copyWith(paidAmount: 75000);
      final scheduledAfterPaid = await service.scheduleDebtReminder(paidOffNow);
      expect(scheduledAfterPaid, isFalse);
      expect(driver.scheduled.containsKey(notifId), isFalse);
      expect(service.scheduledDebtIds, isEmpty);
    });

    test('sendTestNotification meminta izin dan mengirim notifikasi uji instan', () async {
      final sampleDebt = DebtModel(
        id: 'debt-overdue',
        userId: 'owner-1',
        customerId: 'cust-1',
        description: 'Minyak Goreng 2L',
        totalAmount: 40000,
        paidAmount: 0,
        transactionDate: DateTime(2026, 12, 10),
        dueDate: DateTime(2026, 12, 19),
      );

      final granted = await service.sendTestNotification(
        sampleDebt: sampleDebt,
        customerName: 'Pak Budi',
      );

      expect(granted, isTrue);
      expect(driver.shownImmediate.length, 1);
      expect(driver.shownImmediate.first['title'], contains('Pak Budi'));
      expect(driver.shownImmediate.first['body'], contains('Rp40.000'));
      expect(driver.shownImmediate.first['payload'], 'debt-overdue');
    });
  });
}
