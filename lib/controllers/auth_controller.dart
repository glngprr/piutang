import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/services/auth_service.dart';

class AuthController extends GetxController {
  AuthController(this._authService);

  final AuthService _authService;

  /// Pengguna yang sedang login (`null` jika belum login).
  final Rxn<User> firebaseUser = Rxn<User>();

  /// `true` selama proses login/register/logout berlangsung.
  final RxBool isLoading = false.obs;

  /// Pesan error terakhir untuk ditampilkan di UI (`null` jika tidak ada).
  final RxnString errorMessage = RxnString();

  String get displayName {
    final name = firebaseUser.value?.displayName;
    if (name == null || name.trim().isEmpty) return 'Pemilik Warung';
    return name;
  }

  String get email => firebaseUser.value?.email ?? '-';

  @override
  void onInit() {
    super.onInit();
    firebaseUser.value = _authService.currentUser;
    // Setiap event authStateChanges() otomatis menjadi nilai firebaseUser.
    firebaseUser.bindStream(_authService.authStateChanges);
    // Setiap firebaseUser berubah, arahkan ke halaman yang sesuai.
    ever<User?>(firebaseUser, _handleAuthChanged);
  }

  void _handleAuthChanged(User? user) {
    final route = Get.currentRoute;
    final onAuthPage = route == Routes.login || route == Routes.register;

    if (user == null) {
      if (!onAuthPage) Get.offAllNamed(Routes.login);
    } else {
      if (onAuthPage) Get.offAllNamed(Routes.home);
    }
  }

  void clearError() => errorMessage.value = null;

  Future<void> login(String email, String password) async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;
    try {
      await _authService.login(email: email.trim(), password: password);
      // Navigasi ke Home dilakukan oleh _handleAuthChanged.
    } on AuthFailure catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan. Coba lagi.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = null;
    try {
      await _authService.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );
      // Nama diperbarui setelah akun dibuat, jadi segarkan state agar
      // UI menampilkan nama terbaru.
      firebaseUser.value = _authService.currentUser;
      firebaseUser.refresh();
    } on AuthFailure catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan. Coba lagi.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    if (isLoading.value) return;
    isLoading.value = true;
    try {
      await _authService.logout();
      errorMessage.value = null;
      // Navigasi ke Login dilakukan oleh _handleAuthChanged.
    } catch (_) {
      Get.snackbar('Gagal keluar', 'Terjadi kesalahan saat keluar. Coba lagi.');
    } finally {
      isLoading.value = false;
    }
  }
}
