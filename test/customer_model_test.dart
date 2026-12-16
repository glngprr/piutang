import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/models/customer_model.dart';

void main() {
  group('CustomerModel', () {
    test('membuat CustomerModel dengan seluruh field', () {
      const customer = CustomerModel(
        id: 'cust-1',
        userId: 'user-1',
        name: 'Budi Santoso',
        phone: '081234567890',
      );

      expect(customer.id, 'cust-1');
      expect(customer.userId, 'user-1');
      expect(customer.name, 'Budi Santoso');
      expect(customer.phone, '081234567890');
    });

    test('membuat CustomerModel dengan phone null', () {
      const customer = CustomerModel(
        id: 'cust-2',
        userId: 'user-1',
        name: 'Siti Aminah',
        phone: null,
      );

      expect(customer.id, 'cust-2');
      expect(customer.userId, 'user-1');
      expect(customer.name, 'Siti Aminah');
      expect(customer.phone, isNull);
    });

    test('toMap mengonversi seluruh field dengan key skema yang benar', () {
      const customer = CustomerModel(
        id: 'cust-1',
        userId: 'user-1',
        name: 'Budi Santoso',
        phone: '081234567890',
      );

      expect(customer.toMap(), <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'user-1',
        'name': 'Budi Santoso',
        'phone': '081234567890',
      });
    });

    test('fromMap membentuk CustomerModel dari map yang valid', () {
      final map = <String, dynamic>{
        'id': 'cust-1',
        'user_id': 'user-1',
        'name': 'Budi Santoso',
        'phone': '081234567890',
      };

      final customer = CustomerModel.fromMap(map);

      expect(
        customer,
        const CustomerModel(
          id: 'cust-1',
          userId: 'user-1',
          name: 'Budi Santoso',
          phone: '081234567890',
        ),
      );
    });

    test('nilai phone null terjaga saat toMap dan fromMap', () {
      const original = CustomerModel(
        id: 'cust-2',
        userId: 'user-1',
        name: 'Siti Aminah',
      );

      final map = original.toMap();
      expect(map.containsKey('phone'), isTrue);
      expect(map['phone'], isNull);

      final restored = CustomerModel.fromMap(map);
      expect(restored.phone, isNull);
      expect(restored, original);
    });

    test('fromMap menerima map tanpa key phone sebagai null', () {
      final customer = CustomerModel.fromMap(<String, dynamic>{
        'id': 'cust-3',
        'user_id': 'user-1',
        'name': 'Agus',
      });

      expect(customer.phone, isNull);
    });

    test('copyWith memperbarui properti terpilih dan menjaga sisanya', () {
      const original = CustomerModel(
        id: 'cust-1',
        userId: 'user-1',
        name: 'Budi Santoso',
        phone: '081234567890',
      );

      final updated = original.copyWith(name: 'Budi Wijaya');

      expect(updated.id, 'cust-1');
      expect(updated.userId, 'user-1');
      expect(updated.name, 'Budi Wijaya');
      expect(updated.phone, '081234567890');
    });

    test('copyWith dapat mengubah phone yang ada menjadi null', () {
      const original = CustomerModel(
        id: 'cust-1',
        userId: 'user-1',
        name: 'Budi Santoso',
        phone: '081234567890',
      );

      final updated = original.copyWith(phone: null);

      expect(updated.id, 'cust-1');
      expect(updated.userId, 'user-1');
      expect(updated.name, 'Budi Santoso');
      expect(updated.phone, isNull);
    });

    group('fromMap validasi field tidak valid atau hilang', () {
      test('melempar FormatException jika id hilang atau bukan String', () {
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'user_id': 'user-1',
            'name': 'Budi',
          }),
          throwsFormatException,
        );
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 123,
            'user_id': 'user-1',
            'name': 'Budi',
          }),
          throwsFormatException,
        );
      });

      test('melempar FormatException jika user_id hilang atau kosong', () {
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'name': 'Budi',
          }),
          throwsFormatException,
        );
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'user_id': '   ',
            'name': 'Budi',
          }),
          throwsFormatException,
        );
      });

      test('melempar FormatException jika name hilang, null, atau kosong', () {
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'user_id': 'user-1',
          }),
          throwsFormatException,
        );
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'user_id': 'user-1',
            'name': null,
          }),
          throwsFormatException,
        );
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'user_id': 'user-1',
            'name': '',
          }),
          throwsFormatException,
        );
      });

      test('melempar FormatException jika phone bertipe selain String/null', () {
        expect(
          () => CustomerModel.fromMap(<String, dynamic>{
            'id': 'cust-1',
            'user_id': 'user-1',
            'name': 'Budi',
            'phone': 8123456789,
          }),
          throwsFormatException,
        );
      });
    });
  });
}
