import 'package:firebase_auth/firebase_auth.dart';

/// Error autentikasi yang sudah berisi pesan siap tampil kepada pengguna.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService {
  // Diambil saat dibutuhkan (bukan saat objek dibuat) agar kelas ini
  // aman dibuat sebelum/tanpa Firebase, misalnya pada unit test.
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Stream status login: `User` saat login, `null` saat logout.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Pengguna saat ini, atau `null` jika belum login.
  User? get currentUser => _auth.currentUser;

  /// Menunggu status login pertama setelah Firebase siap.
  /// Dipakai saat aplikasi dibuka untuk menentukan halaman awal.
  Future<bool> hasActiveSession() async {
    final user = await authStateChanges.first;
    return user != null;
  }

  /// Membuat akun baru. Pengguna otomatis login setelah akun dibuat.
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFromCode(e.code));
    }

    // Akun sudah berhasil dibuat. Jika penyimpanan nama gagal (misalnya
    // jaringan putus), pendaftaran tetap dianggap berhasil.
    try {
      await credential.user?.updateDisplayName(name);
      await credential.user?.reload();
    } on FirebaseAuthException {
      // Diabaikan dengan sengaja: nama bisa diatur ulang nanti.
    }
  }

  /// Login dengan email dan password.
  Future<void> login({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFromCode(e.code));
    }
  }

  /// Keluar dari akun.
  Future<void> logout() => _auth.signOut();

  /// Menerjemahkan kode error Firebase menjadi pesan Indonesia.
  static String messageFromCode(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email sudah digunakan. Gunakan email lain atau masuk.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Periksa jaringan Anda.';
      case 'operation-not-allowed':
        return 'Login Email/Password belum diaktifkan di Firebase Console.';
      default:
        return 'Terjadi kesalahan autentikasi. Coba lagi.';
    }
  }
}
