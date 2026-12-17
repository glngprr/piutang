/// Status sinkronisasi data lokal SQLite terhadap Cloud Firestore.
abstract class SyncStatus {
  SyncStatus._();

  static const String synced = 'synced';
  static const String pendingCreate = 'pending_create';
  static const String pendingUpdate = 'pending_update';
  static const String pendingArchive = 'pending_archive';
  static const String pendingRestore = 'pending_restore';
  static const String pendingDelete = 'pending_delete';
}

/// Status pelunasan dan jatuh tempo transaksi utang sesuai `docs/requirement.md`.
enum DebtStatus {
  belumDibayar('Belum dibayar'),
  belumLunas('Belum lunas'),
  lunas('Lunas'),
  terlambat('Terlambat');

  const DebtStatus(this.label);

  final String label;
}

/// Model data transaksi utang pelanggan sesuai rancangan entitas `Debts`.
class DebtModel {
  const DebtModel({
    required this.id,
    required this.userId,
    required this.customerId,
    required this.description,
    required this.totalAmount,
    this.paidAmount = 0,
    required this.transactionDate,
    required this.dueDate,
    this.isArchived = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String customerId;
  final String description;
  final int totalAmount;
  final int paidAmount;
  final DateTime transactionDate;
  final DateTime dueDate;
  final bool isArchived;
  final String syncStatus;

  /// Sisa utang = Total Utang - Total Pembayaran.
  int get remainingAmount {
    final remaining = totalAmount - paidAmount;
    return remaining < 0 ? 0 : remaining;
  }

  /// `true` apabila seluruh utang telah dilunasi.
  bool get isPaidOff => remainingAmount == 0;

  /// `true` apabila transaksi sudah pernah menerima pembayaran cicilan.
  bool get hasPayments => paidAmount > 0;

  /// `true` apabila masih ada perubahan lokal yang belum tersinkron ke Firestore.
  bool get isPendingSync => syncStatus != SyncStatus.synced;

  /// Memeriksa apakah tanggal jatuh tempo sudah lewat dan belum lunas.
  bool isOverdue([DateTime? referenceDate]) {
    if (isPaidOff) return false;
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return due.isBefore(today);
  }

  /// Menentukan status transaksi sesuai aturan bisnis pada `docs/requirement.md`.
  DebtStatus resolveStatus([DateTime? referenceDate]) {
    if (isPaidOff) return DebtStatus.lunas;
    if (isOverdue(referenceDate)) return DebtStatus.terlambat;
    if (paidAmount <= 0) return DebtStatus.belumDibayar;
    return DebtStatus.belumLunas;
  }

  /// Map untuk penyimpanan remote Cloud Firestore (`Debts` schema + arsip).
  Map<String, dynamic> toFirestoreMap() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'customer_id': customerId,
      'description': description,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'transaction_date': transactionDate.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'is_archived': isArchived,
    };
  }

  /// Map untuk penyimpanan lokal SQLite pada tabel `debts`.
  Map<String, dynamic> toSqliteMap({DateTime? updatedAt}) {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'customer_id': customerId,
      'description': description,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'transaction_date': transactionDate.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'is_archived': isArchived ? 1 : 0,
      'sync_status': syncStatus,
      'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  /// Membentuk [DebtModel] dari map SQLite maupun Cloud Firestore.
  factory DebtModel.fromMap(Map<String, dynamic> map) {
    final id = _readRequiredString(map, 'id');
    final userId = _readRequiredString(map, 'user_id');
    final customerId = _readRequiredString(map, 'customer_id');
    final description = _readRequiredString(map, 'description');

    final totalAmount = _readRequiredInt(map, 'total_amount');
    if (totalAmount <= 0) {
      throw const FormatException('Field "total_amount" harus lebih dari 0.');
    }

    final paidAmount = _readOptionalInt(map, 'paid_amount') ?? 0;
    if (paidAmount < 0) {
      throw const FormatException('Field "paid_amount" tidak boleh negatif.');
    }

    final transactionDate = _readRequiredDate(map, 'transaction_date');
    final dueDate = _readRequiredDate(map, 'due_date');

    final rawArchived = map['is_archived'];
    final bool isArchived;
    if (rawArchived == null) {
      isArchived = false;
    } else if (rawArchived is bool) {
      isArchived = rawArchived;
    } else if (rawArchived is int) {
      isArchived = rawArchived == 1;
    } else {
      throw const FormatException(
        'Field "is_archived" harus berupa bool atau int.',
      );
    }

    final rawSync = map['sync_status'];
    final syncStatus =
        rawSync is String && rawSync.isNotEmpty ? rawSync : SyncStatus.synced;

    return DebtModel(
      id: id,
      userId: userId,
      customerId: customerId,
      description: description,
      totalAmount: totalAmount,
      paidAmount: paidAmount,
      transactionDate: transactionDate,
      dueDate: dueDate,
      isArchived: isArchived,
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

  static int? _readOptionalInt(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value == null) return null;
    if (value is int) return value;
    throw FormatException('Field "$key" harus berupa integer atau null.');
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

  DebtModel copyWith({
    String? id,
    String? userId,
    String? customerId,
    String? description,
    int? totalAmount,
    int? paidAmount,
    DateTime? transactionDate,
    DateTime? dueDate,
    bool? isArchived,
    String? syncStatus,
  }) {
    return DebtModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      customerId: customerId ?? this.customerId,
      description: description ?? this.description,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      transactionDate: transactionDate ?? this.transactionDate,
      dueDate: dueDate ?? this.dueDate,
      isArchived: isArchived ?? this.isArchived,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DebtModel &&
        other.id == id &&
        other.userId == userId &&
        other.customerId == customerId &&
        other.description == description &&
        other.totalAmount == totalAmount &&
        other.paidAmount == paidAmount &&
        other.transactionDate == transactionDate &&
        other.dueDate == dueDate &&
        other.isArchived == isArchived &&
        other.syncStatus == syncStatus;
  }

  @override
  int get hashCode => Object.hash(
        id,
        userId,
        customerId,
        description,
        totalAmount,
        paidAmount,
        transactionDate,
        dueDate,
        isArchived,
        syncStatus,
      );

  @override
  String toString() {
    return 'DebtModel(id: $id, customerId: $customerId, '
        'totalAmount: $totalAmount, paidAmount: $paidAmount, '
        'dueDate: ${dueDate.toIso8601String()}, syncStatus: $syncStatus)';
  }
}
