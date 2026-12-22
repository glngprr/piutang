import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Ringkasan hasil penjadwalan pengingat jatuh tempo transaksi utang.
class ReminderSyncSummary {
  const ReminderSyncSummary({
    required this.scheduledCount,
    required this.cancelledCount,
  });

  final int scheduledCount;
  final int cancelledCount;
}

/// Abstraksi driver notifikasi lokal agar [NotificationService] dapat diuji
/// secara unit/widget test tanpa bergantung pada channel platform native.
abstract class LocalNotificationDriver {
  Future<void> initialize({void Function(String? payload)? onTap});

  Future<bool> requestPermission();

  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    String? payload,
  });

  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    String? payload,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

class _FlutterLocalNotificationDriver implements LocalNotificationDriver {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _tzInitialized = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    NotificationService.channelId,
    NotificationService.channelName,
    channelDescription: NotificationService.channelDescription,
    importance: Importance.high,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
  );

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
  );

  void _ensureTimezone() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    _tzInitialized = true;
  }

  @override
  Future<void> initialize({void Function(String? payload)? onTap}) async {
    _ensureTimezone();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          onTap?.call(response.payload);
        },
      );
    } catch (_) {
      // Aman diabaikan pada platform yang tidak mendukung plugin native.
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await androidImpl?.requestNotificationsPermission();
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosImpl = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await iosImpl?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _notificationDetails,
        payload: payload,
      );
    } catch (_) {
      // Diabaikan agar tidak crash pada platform non-mobile.
    }
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    String? payload,
  }) async {
    _ensureTimezone();
    try {
      final tzDate = tz.TZDateTime.from(scheduledAt, tz.local);
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzDate,
        notificationDetails: _notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } catch (_) {
      // Fallback aman apabila platform tidak mendukung penjadwalan alarm.
    }
  }

  @override
  Future<void> cancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}

/// Layanan pengingat jatuh tempo berbasis notifikasi lokal terjadwal
/// untuk pemilik warung (memenuhi ketentuan fitur perangkat & BR-10).
class NotificationService {
  NotificationService({
    LocalNotificationDriver? driver,
    DateTime Function()? clock,
  })  : _driver = driver ?? _FlutterLocalNotificationDriver(),
        _clock = clock ?? DateTime.now;

  static const String channelId = 'piutang_due_reminders';
  static const String channelName = 'Pengingat Jatuh Tempo PIUTANG';
  static const String channelDescription =
      'Notifikasi pengingat transaksi utang pelanggan yang mendekati atau melewati jatuh tempo.';
  static const int testNotificationId = 999999;

  final LocalNotificationDriver _driver;
  final DateTime Function() _clock;

  final Set<String> _scheduledDebtIds = <String>{};
  bool _isInitialized = false;
  bool _hasPermission = false;
  String? lastTappedPayload;

  bool get isInitialized => _isInitialized;
  bool get hasPermission => _hasPermission;
  Set<String> get scheduledDebtIds => Set<String>.unmodifiable(_scheduledDebtIds);

  /// Menginisialisasi plugin notifikasi lokal satu kali.
  Future<void> initialize({void Function(String? payload)? onTap}) async {
    if (_isInitialized) return;
    await _driver.initialize(
      onTap: (payload) {
        lastTappedPayload = payload;
        onTap?.call(payload);
      },
    );
    _isInitialized = true;
  }

  /// Meminta izin notifikasi (Android 13+ `POST_NOTIFICATIONS` / iOS).
  Future<bool> requestPermission() async {
    await initialize();
    _hasPermission = await _driver.requestPermission();
    return _hasPermission;
  }

  /// Menghasilkan ID integer 31-bit positif yang deterministik per `debtId`.
  static int notificationIdForDebt(String debtId) {
    int hash = 0;
    for (final unit in debtId.codeUnits) {
      hash = ((hash * 31) + unit) & 0x7fffffff;
    }
    if (hash == 0 || hash == testNotificationId) {
      return (hash + 7) & 0x7fffffff;
    }
    return hash;
  }

  /// Menentukan waktu jadwal pengingat pada pukul 08:00 tanggal jatuh tempo.
  /// Jika tanggal jatuh tempo hari ini (lewat pukul 08:00) atau sudah lewat,
  /// menjadwalkan 1 menit ke depan agar pemilik segera mendapat pengingat.
  DateTime computeReminderDateTime(DateTime dueDate, {DateTime? now}) {
    final reference = now ?? _clock();
    final morningOfDue = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
      8,
      0,
    );
    if (morningOfDue.isAfter(reference)) {
      return morningOfDue;
    }
    return reference.add(const Duration(minutes: 1));
  }

  /// Menjadwalkan notifikasi jatuh tempo untuk satu transaksi utang.
  ///
  /// Sesuai **BR-10**, transaksi yang sudah lunas (`isPaidOff`) atau diarsipkan
  /// (`isArchived`) tidak dijadwalkan; pengingat sebelumnya langsung dibatalkan.
  Future<bool> scheduleDebtReminder(
    DebtModel debt, {
    String? customerName,
  }) async {
    await initialize();
    final notifId = notificationIdForDebt(debt.id);

    if (debt.isPaidOff || debt.isArchived) {
      await _driver.cancel(notifId);
      _scheduledDebtIds.remove(debt.id);
      return false;
    }

    final now = _clock();
    final scheduledAt = computeReminderDateTime(debt.dueDate, now: now);
    final labelCustomer =
        (customerName != null && customerName.trim().isNotEmpty)
            ? customerName.trim()
            : 'Pelanggan';
    final remainingText = DebtController.formatRupiah(debt.remainingAmount);
    final dueText = DebtController.formatDate(debt.dueDate);
    final isOverdue = debt.isOverdue(now);

    final title = isOverdue
        ? 'Utang Terlambat: $labelCustomer'
        : 'Jatuh Tempo Utang: $labelCustomer';
    final body =
        '${debt.description} • Sisa $remainingText (Tempo $dueText)';

    await _driver.scheduleAt(
      id: notifId,
      title: title,
      body: body,
      scheduledAt: scheduledAt,
      payload: debt.id,
    );
    _scheduledDebtIds.add(debt.id);
    return true;
  }

  /// Membatalkan notifikasi jatuh tempo untuk transaksi utang tertentu.
  Future<void> cancelDebtReminder(String debtId) async {
    await initialize();
    await _driver.cancel(notificationIdForDebt(debtId));
    _scheduledDebtIds.remove(debtId);
  }

  /// Menyelaraskan seluruh pengingat jatuh tempo berdasarkan daftar utang terkini.
  Future<ReminderSyncSummary> syncDebtReminders(
    List<DebtModel> debts, {
    String Function(String customerId)? customerNameResolver,
  }) async {
    await initialize();
    int scheduled = 0;
    int cancelled = 0;

    final activeIds = <String>{};
    for (final debt in debts) {
      if (debt.isPaidOff || debt.isArchived) {
        await cancelDebtReminder(debt.id);
        cancelled++;
      } else {
        final name = customerNameResolver?.call(debt.customerId);
        final ok = await scheduleDebtReminder(debt, customerName: name);
        if (ok) {
          scheduled++;
          activeIds.add(debt.id);
        }
      }
    }

    // Batalkan pengingat untuk utang yang sudah tidak ada di daftar aktif.
    final staleIds = _scheduledDebtIds
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final staleId in staleIds) {
      await cancelDebtReminder(staleId);
      cancelled++;
    }

    return ReminderSyncSummary(
      scheduledCount: scheduled,
      cancelledCount: cancelled,
    );
  }

  /// Mengirim notifikasi uji secara instan agar alur pengingat jatuh tempo
  /// dapat diverifikasi dan didemonstrasikan langsung di perangkat Android.
  Future<bool> sendTestNotification({
    DebtModel? sampleDebt,
    String? customerName,
  }) async {
    await initialize();
    final granted = await requestPermission();

    final String title;
    final String body;
    final String? payload;

    if (sampleDebt != null && !sampleDebt.isPaidOff) {
      final name = (customerName != null && customerName.trim().isNotEmpty)
          ? customerName.trim()
          : 'Pelanggan';
      title = 'Pengingat Jatuh Tempo: $name';
      body =
          '${sampleDebt.description} • Sisa ${DebtController.formatRupiah(sampleDebt.remainingAmount)} '
          '(Tempo ${DebtController.formatDate(sampleDebt.dueDate)})';
      payload = sampleDebt.id;
    } else {
      title = 'Pengingat Jatuh Tempo PIUTANG';
      body =
          'Notifikasi pengingat jatuh tempo aktif. Transaksi utang yang belum lunas akan diingatkan otomatis.';
      payload = 'test_reminder';
    }

    await _driver.showImmediate(
      id: testNotificationId,
      title: title,
      body: body,
      payload: payload,
    );
    return granted;
  }

  /// Membatalkan seluruh notifikasi terjadwal.
  Future<void> cancelAll() async {
    await initialize();
    await _driver.cancelAll();
    _scheduledDebtIds.clear();
  }
}
