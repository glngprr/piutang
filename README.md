# PIUTANG — Aplikasi Pencatatan Utang-Piutang Warung

Aplikasi mobile Android berbasis **Flutter & Dart** untuk membantu pemilik warung mencatat pelanggan, transaksi utang, pembayaran cicilan, menghitung sisa utang otomatis, melihat ringkasan piutang pada Dashboard, serta menerima pengingat jatuh tempo.

Model aplikasi: **Single Warung** (satu akun pemilik mengelola satu warung; pelanggan tidak memerlukan akun aplikasi).

---

## Fitur Utama

### Tahap 1 — Fondasi & Manajemen Pelanggan
- **Autentikasi Firebase**: Register, Login, Logout, dan persistensi sesi saat aplikasi ditutup dan dibuka kembali.
- **Profil Pemilik**: Menampilkan nama, email, dan konfirmasi keluar.
- **CRUD Pelanggan**: Tambah, lihat, ubah, arsipkan (soft delete), pulihkan, dan hapus permanen pelanggan terarsip dengan validasi input dan konfirmasi.

### Tahap 2 — Penyimpanan Lokal SQLite & Manajemen Utang
- **SQLite (`piutang_local.db`)**: Penyimpanan lokal relasional (`customers`, `debts`, `payments`) dengan `PRAGMA foreign_keys = ON` agar data tetap dapat dibuka dan dicatat saat offline.
- **Sinkronisasi Offline-Online**: Antrean perubahan lokal (`SyncStatus`) dan sinkronisasi berurutan ke Cloud Firestore (`customers -> debts -> payments`) memakai UUID v4 sehingga retry bebas duplikasi.
- **CRUD Utang**: Pencatatan transaksi utang dengan validasi nominal bulat `> 0` dan `dueDate >= transactionDate`, pencarian, filter status (`Belum dibayar`, `Belum lunas`, `Lunas`, `Terlambat`), arsip, dan proteksi **BR-12** (transaksi yang sudah memiliki pembayaran tidak boleh dihapus permanen).

### Tahap 3 — Pembayaran Cicilan, Dashboard & Notifikasi Jatuh Tempo
- **Pembayaran Cicilan & Riwayat (`PaymentModel`, `PaymentRepository`, `PaymentController`)**:
  - Pencatatan cicilan sebagian atau pelunasan cepat (**Bayar Lunas**).
  - Validasi aturan bisnis **BR-06** (`amount > 0`), **BR-07** (`amount <= remainingAmount`), **BR-08** (transaksi lunas menolak pembayaran tambahan), dan **BR-09** (setiap cicilan tersimpan sebagai riwayat tersendiri di SQLite & Cloud Firestore secara atomik via `WriteBatch`).
  - Perhitungan sisa utang (`totalAmount - paidAmount`), progress bar pelunasan, dan pembaruan status otomatis.
  - Pintasan **Kirim Pengingat via WhatsApp** secara manual apabila pelanggan memiliki nomor telepon.
- **Dashboard PIUTANG (`HomeView` & `DashboardController`)**:
  - Ringkasan **Total Sisa Piutang**, **Jumlah Pelanggan Berutang**, jumlah utang aktif, utang terlambat, dan utang lunas.
  - Daftar transaksi mendesak (terlambat / jatuh tempo dalam 7 hari) dengan navigasi langsung ke detail utang.
  - Banner mode offline & status antrean sinkronisasi, serta navigasi terstruktur (**Bottom Navigation**: Dashboard, Pelanggan, Utang, Profil).
- **Pengingat Jatuh Tempo (`NotificationService`)**:
  - Penjadwalan notifikasi lokal Android (`flutter_local_notifications` + `timezone`) untuk setiap transaksi yang belum lunas dan tidak terarsip.
  - Penanganan izin notifikasi Android 13+ (`POST_NOTIFICATIONS`) dan pembatalan otomatis saat utang lunas atau diarsipkan (**BR-10**).
  - Tombol **Uji Notifikasi** langsung di Dashboard untuk memverifikasi dan mendemonstrasikan alur notifikasi.

---

## Arsitektur & Struktur Folder

Kode memisahkan tanggung jawab **Model, Service/Repository, Controller (GetX), Binding/Route, dan View** (tanpa logika bisnis di widget tampilan):

```text
lib/
├── main.dart
├── firebase_options.dart
├── app/
│   ├── bindings/
│   │   ├── initial_binding.dart
│   │   ├── dashboard_binding.dart
│   │   ├── customer_binding.dart
│   │   └── debt_binding.dart
│   └── routes/
│       ├── app_routes.dart
│       └── app_pages.dart
├── models/
│   ├── customer_model.dart
│   ├── debt_model.dart
│   └── payment_model.dart
├── services/
│   ├── auth_service.dart
│   ├── database_service.dart
│   ├── firestore_service.dart
│   ├── customer_repository.dart
│   ├── debt_repository.dart
│   ├── payment_repository.dart
│   └── notification_service.dart
├── controllers/
│   ├── auth_controller.dart
│   ├── dashboard_controller.dart
│   ├── customer_controller.dart
│   ├── debt_controller.dart
│   └── payment_controller.dart
└── views/
    ├── auth/
    ├── dashboard/
    ├── customers/
    ├── debts/
    └── profile/
```

---

## Cara Menjalankan Proyek

### Prasyarat
- Flutter SDK `>= 3.38.x` (Dart `^3.10.0`)
- Android SDK & perangkat Android nyata atau Emulator Android (disarankan karena `sqflite` & notifikasi lokal berjalan native di Android)
- Proyek Firebase terhubung (`android/app/google-services.json` & `lib/firebase_options.dart`)

### 1. Instalasi Dependency
```bash
flutter pub get
```

### 2. Deploy Aturan Keamanan Firestore
Pastikan aturan koleksi `customers`, `debts`, dan `payments` di [`firestore.rules`](firestore.rules) telah di-deploy ke Firebase:
```bash
firebase deploy --only firestore:rules
```

### 3. Menjalankan Aplikasi (Android)
```bash
flutter run
```

### 4. Analisis Statis & Pengujian
```bash
flutter analyze
flutter test
```

### 5. Build APK Release
```bash
flutter build apk --release
```
Hasil APK tersimpan di `build/app/outputs/flutter-apk/app-release.apk`.

---

## Skenario Demo Aplikasi
1. **Autentikasi**: Register/Login akun pemilik warung -> tutup & buka ulang aplikasi untuk membuktikan sesi bertahan.
2. **Manajemen Pelanggan**: Tambah pelanggan beserta nomor telepon -> ubah data -> coba arsipkan & pulihkan.
3. **Pencatatan Utang**: Catat utang baru untuk pelanggan -> verifikasi validasi nominal & tanggal jatuh tempo.
4. **Pembayaran Cicilan & Pelunasan**: Buka Detail Utang -> coba nominal melebihi sisa utang (ditolak) -> catat cicilan sebagian -> cek riwayat pembayaran & sisa utang -> lunasi memakai **Bayar Lunas** -> tombol pembayaran otomatis nonaktif (**BR-08**).
5. **Mode Offline -> Online**: Aktifkan Airplane Mode -> catat utang/pembayaran (tersimpan di SQLite dengan indikator pending) -> nyalakan internet -> ketuk **Sinkronkan** -> data terkirim ke Firestore tanpa duplikasi.
6. **Dashboard & Notifikasi Jatuh Tempo**: Periksa Total Sisa Piutang & Jumlah Pelanggan Berutang di Dashboard -> ketuk **Uji Notifikasi** untuk menampilkan notifikasi pengingat jatuh tempo.
