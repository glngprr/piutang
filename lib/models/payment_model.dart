import 'package:piutang/models/debt_model.dart';

/// Model data pembayaran cicilan atau pelunasan transaksi utang
/// sesuai rancangan entitas `Payments` pada `docs/requirement.md`.
class PaymentModel {
  const PaymentModel({
    required this.id,
    required this.userId,
    required this.debtId,
    required this.amount,
    required this.paymentDate,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String debtId;
  final int amount;
  final DateTime paymentDate;
  final String syncStatus;

  /// `true` apabila catatan pembayaran lokal belum tersinkron ke Firestore.
  bool get isPendingSync => syncStatus != SyncStatus.synced;

  /// Map untuk penyimpanan remote Cloud Firestore pada koleksi `payments`.
  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'debt_id': debtId,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
    };
  }

  /// Map untuk penyimpanan lokal SQLite pada tabel `payments`.
  Map<String, dynamic> toSqliteMap({DateTime? updatedAt}) {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'debt_id': debtId,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
      'sync_status': syncStatus,
      'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  /// Membentuk [PaymentModel] dari map SQLite maupun Cloud Firestore.
  factory PaymentModel.fromMap(Map<String, dynamic> map) {
    final id = _readRequiredString(map, 'id');
    final userId = _readRequiredString(map, 'user_id');
    final debtId = _readRequiredString(map, 'debt_id');

    final amount = _readRequiredInt(map, 'amount');
    if (amount <= 0) {
      throw const FormatException('Field "amount" harus lebih dari 0.');
    }

    final paymentDate = _readRequiredDate(map, 'payment_date');

    final rawSync = map['sync_status'];
    final syncStatus =
        rawSync is String && rawSync.isNotEmpty ? rawSync : SyncStatus.synced;

    return PaymentModel(
      id: id,
      userId: userId,
      debtId: debtId,
      amount: amount,
      paymentDate: paymentDate,
      syncStatus: syncStatus,
    );
  }

  static String _readRequiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Field "$key" wajib berupa String tidak kosong.');
    }
    return value;
  }

  static int _readRequiredInt(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is int) return value;
    throw FormatException('Field "$key" wajib berupa integer.');
  }

  static DateTime _readRequiredDate(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is DateTime) return value;
    if (value is String && value.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }
    // Mendukung Timestamp Firestore tanpa bergantung langsung pada import-nya.
    if (value != null) {
      try {
        final dynamic dyn = value;
        final converted = dyn.toDate();
        if (converted is DateTime) return converted;
      } catch (_) {}
    }
    throw FormatException('Field "$key" wajib berupa tanggal yang valid.');
  }

  PaymentModel copyWith({
    String? id,
    String? userId,
    String? debtId,
    int? amount,
    DateTime? paymentDate,
    String? syncStatus,
  }) {
    return PaymentModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      debtId: debtId ?? this.debtId,
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PaymentModel &&
        other.id == id &&
        other.userId == userId &&
        other.debtId == debtId &&
        other.amount == amount &&
        other.paymentDate == paymentDate &&
        other.syncStatus == syncStatus;
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, debtId, amount, paymentDate, syncStatus);

  @override
  String toString() {
    return 'PaymentModel(id: $id, debtId: $debtId, amount: $amount, '
        'paymentDate: ${paymentDate.toIso8601String()}, syncStatus: $syncStatus)';
  }
}
