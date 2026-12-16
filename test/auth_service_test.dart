import 'package:flutter_test/flutter_test.dart';
import 'package:piutang/services/auth_service.dart';

void main() {
  group('AuthService.messageFromCode', () {
    test('email sudah digunakan', () {
      expect(
        AuthService.messageFromCode('email-already-in-use'),
        contains('sudah digunakan'),
      );
    });

    test('format email tidak valid', () {
      expect(
        AuthService.messageFromCode('invalid-email'),
        contains('tidak valid'),
      );
    });

    test('password lemah', () {
      expect(
        AuthService.messageFromCode('weak-password'),
        contains('6 karakter'),
      );
    });

    test('kredensial salah memakai satu pesan yang sama', () {
      const expected = 'Email atau password salah.';
      expect(AuthService.messageFromCode('user-not-found'), expected);
      expect(AuthService.messageFromCode('wrong-password'), expected);
      expect(AuthService.messageFromCode('invalid-credential'), expected);
    });

    test('jaringan gagal', () {
      expect(
        AuthService.messageFromCode('network-request-failed'),
        contains('koneksi'),
      );
    });

    test('kode tidak dikenal memakai pesan umum', () {
      expect(AuthService.messageFromCode('kode-aneh'), contains('kesalahan'));
    });
  });
}
