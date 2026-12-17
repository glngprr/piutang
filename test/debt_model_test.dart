import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';

void main() {
  group('DebtModel', () {
    final txDate = DateTime(2026, 12, 10);
    final dueDate = DateTime(2026, 12, 20);

    test('menghitung remainingAmount, isPaidOff, dan status dengan akurat', () {
      final belumBayar = DebtModel(
        id: 'debt-1',
        userId: 'owner-1',
        customerId: 'cust-1',
        description: 'Beras 10kg',
        totalAmount: 150000,
        paidAmount: 0,
        transactionDate: txDate,
        dueDate: dueDate,
      );
      expect(belumBayar.remainingAmount, 150000);
      expect(belumBayar.isPaidOff, isFalse);
      expect(belumBayar.hasPayments, isFalse);
      expect(
        belumBayar.resolveStatus(DateTime(2026, 12, 15)),
        DebtStatus.belumDibayar,
      );

      final cicilan = belumBayar.copyWith(paidAmount: 50000);
      expect(cicilan.remainingAmount, 100000);
      expect(cicilan.hasPayments, isTrue);
      expect(
        cicilan.resolveStatus(DateTime(2026, 12, 15)),
        DebtStatus.belumLunas,
      );

      // Melewati jatuh tempo dan masih ada sisa -> Terlambat
      expect(
        cicilan.resolveStatus(DateTime(2026, 12, 21)),
        DebtStatus.terlambat,
      );

      // Jatuh tempo hari ini belum dianggap terlambat
      expect(
        cicilan.resolveStatus(DateTime(2026, 12, 20)),
        DebtStatus.belumLunas,
      );

      // Lunas -> tidak terlambat meskipun melewati dueDate (BR-10)
      final lunas = belumBayar.copyWith(paidAmount: 150000);
      expect(lunas.remainingAmount, 0);
      expect(lunas.isPaidOff, isTrue);
      expect(lunas.resolveStatus(DateTime(2026, 12, 25)), DebtStatus.lunas);
    });

    test('konversi toSqliteMap/toFirestoreMap dan fromMap konsisten', () {
      final model = DebtModel(
        id: 'debt-2',
        userId: 'owner-1',
        customerId: 'cust-2',
        description: 'Gula & Minyak',
        totalAmount: 85000,
        paidAmount: 25000,
        transactionDate: txDate,
        dueDate: dueDate,
        isArchived: true,
        syncStatus: SyncStatus.pendingUpdate,
      );

      final sqliteMap = model.toSqliteMap();
      expect(sqliteMap['is_archived'], 1);
      expect(sqliteMap['sync_status'], SyncStatus.pendingUpdate);
      expect(DebtModel.fromMap(sqliteMap), model);

      final firestoreMap = model.toFirestoreMap();
      expect(firestoreMap['is_archived'], isTrue);
      expect(
        DebtModel.fromMap(firestoreMap),
        model.copyWith(syncStatus: SyncStatus.synced),
      );
    });

    test('fromMap melempar FormatException jika total_amount <= 0', () {
      expect(
        () => DebtModel.fromMap(<String, dynamic>{
          'id': 'd1',
          'user_id': 'u1',
          'customer_id': 'c1',
          'description': 'Test',
          'total_amount': 0,
          'transaction_date': txDate.toIso8601String(),
          'due_date': dueDate.toIso8601String(),
        }),
        throwsFormatException,
      );
    });
  });
}
