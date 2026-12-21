import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/models/payment_model.dart';

void main() {
  group('PaymentModel', () {
    final sampleDate = DateTime(2026, 12, 20, 14, 30);

    test('serialisasi toFirestoreMap dan toSqliteMap sesuai skema Payments', () {
      final payment = PaymentModel(
        id: 'pay-1',
        userId: 'owner-1',
        debtId: 'debt-1',
        amount: 50000,
        paymentDate: sampleDate,
        syncStatus: SyncStatus.pendingCreate,
      );

      final firestoreMap = payment.toFirestoreMap();
      expect(firestoreMap.keys.toSet(), <String>{
        'id',
        'user_id',
        'debt_id',
        'amount',
        'payment_date',
      });
      expect(firestoreMap['amount'], 50000);
      expect(firestoreMap['debt_id'], 'debt-1');

      final sqliteMap = payment.toSqliteMap(updatedAt: sampleDate);
      expect(sqliteMap['sync_status'], SyncStatus.pendingCreate);
      expect(sqliteMap['updated_at'], sampleDate.toIso8601String());
      expect(payment.isPendingSync, isTrue);

      final restored = PaymentModel.fromMap(sqliteMap);
      expect(restored, payment);
    });

    test('fromMap melempar FormatException jika amount <= 0 atau field wajib kosong', () {
      expect(
        () => PaymentModel.fromMap(<String, dynamic>{
          'id': 'pay-1',
          'user_id': 'owner-1',
          'debt_id': 'debt-1',
          'amount': 0,
          'payment_date': sampleDate.toIso8601String(),
        }),
        throwsFormatException,
      );

      expect(
        () => PaymentModel.fromMap(<String, dynamic>{
          'id': 'pay-1',
          'user_id': 'owner-1',
          'debt_id': 'debt-1',
          'amount': -10000,
          'payment_date': sampleDate.toIso8601String(),
        }),
        throwsFormatException,
      );

      expect(
        () => PaymentModel.fromMap(<String, dynamic>{
          'id': '',
          'user_id': 'owner-1',
          'debt_id': 'debt-1',
          'amount': 10000,
          'payment_date': sampleDate.toIso8601String(),
        }),
        throwsFormatException,
      );
    });
  });
}
