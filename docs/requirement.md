# PIUTANG --- Requirement Aplikasi

**Versi:** 2.0\
**Status:** Acuan utama pengembangan\
**Platform:** Android\
**Model aplikasi:** Single Warung\
**Pengguna:** Pemilik warung\
**Framework:** Flutter dan Dart

------------------------------------------------------------------------

## 1. Deskripsi Aplikasi

**PIUTANG** adalah aplikasi mobile sederhana untuk membantu pemilik
warung mencatat dan mengelola utang pelanggan secara digital. Pemilik
dapat menyimpan data pelanggan, mencatat transaksi utang, menerima
pembayaran cicilan, melihat sisa utang, dan memperoleh pengingat jatuh
tempo.

Aplikasi menggunakan model **Single Warung**: satu akun digunakan oleh
satu pemilik untuk mengelola satu warung. Pelanggan tidak perlu memiliki
akun atau login ke aplikasi.

### Tujuan

1.  Mempermudah pencatatan utang pelanggan.
2.  Menghitung sisa utang dan pembayaran secara otomatis.
3.  Menyimpan riwayat transaksi agar mudah diperiksa.
4.  Membantu pemilik mengingat utang yang mendekati jatuh tempo.
5.  Memenuhi seluruh ketentuan teknis dalam brief Tugas Akhir
    Pemrograman Mobile.

## 2. Ruang Lingkup dan Fitur

Fokus aplikasi adalah pencatatan utang-piutang. Fitur di luar kebutuhan
inti tidak menjadi prioritas.

### 2.1 Fitur wajib aplikasi

  -----------------------------------------------------------------------
  No.                     Fitur                   Deskripsi
  ----------------------- ----------------------- -----------------------
  1                       Login dan Register      Pemilik warung membuat
                                                  akun dan masuk ke
                                                  aplikasi.

  2                       Dashboard               Menampilkan total sisa
                                                  piutang dan jumlah
                                                  pelanggan yang masih
                                                  memiliki utang.

  3                       Manajemen Pelanggan     Menambah, melihat,
                                                  mengubah, dan menghapus
                                                  atau mengarsipkan data
                                                  pelanggan.

  4                       Pencatatan Utang        Mencatat pelanggan,
                                                  nominal, deskripsi,
                                                  tanggal transaksi, dan
                                                  tanggal jatuh tempo.

  5                       Pembayaran Cicilan      Mencatat pembayaran
                                                  sebagian atau pelunasan
                                                  dan menghitung sisa
                                                  utang.

  6                       Riwayat Transaksi       Melihat daftar utang
                                                  dan pembayaran yang
                                                  pernah dicatat.

  7                       Pengingat Jatuh Tempo   Memberikan notifikasi
                                                  kepada pemilik warung
                                                  untuk mengingatkan
                                                  transaksi yang
                                                  mendekati atau melewati
                                                  jatuh tempo.

  8                       Profil dan Logout       Menampilkan informasi
                                                  akun dan mengakhiri
                                                  sesi pengguna.
  -----------------------------------------------------------------------

### 2.2 Fitur tambahan (tidak wajib)

Fitur berikut hanya dikerjakan jika seluruh fitur wajib sudah selesai
dan stabil:

-   Pencarian pelanggan.
-   Filter transaksi berdasarkan status.
-   Berbagi pesan pengingat melalui WhatsApp secara manual.
-   Export laporan ke PDF.

Fitur grafik, manajemen stok, kasir, payment gateway, multi-warung,
multi-user, dan akun pelanggan **tidak termasuk ruang lingkup**
aplikasi.

## 3. Halaman dan Navigasi

Aplikasi memiliki minimal lima halaman fungsional sesuai brief.
Rancangan halaman PIUTANG:

  -----------------------------------------------------------------------
  No.                     Halaman                 Fungsi
  ----------------------- ----------------------- -----------------------
  1                       Login / Register        Autentikasi pemilik
                                                  warung.

  2                       Dashboard               Ringkasan piutang dan
                                                  akses ke fitur utama.

  3                       Daftar Pelanggan        Melihat dan mengelola
                                                  pelanggan.

  4                       Form Pelanggan          Menambah atau mengubah
                                                  data pelanggan.

  5                       Daftar Utang            Melihat seluruh
                                                  transaksi utang.

  6                       Detail Utang            Melihat nominal, sisa
                                                  utang, status, dan
                                                  riwayat pembayaran.

  7                       Form Utang / Pembayaran Mencatat utang baru
                                                  atau pembayaran
                                                  cicilan.

  8                       Profil                  Melihat akun dan
                                                  logout.
  -----------------------------------------------------------------------

Navigasi dapat menggunakan **Bottom Navigation** untuk Dashboard,
Pelanggan, Utang, dan Profil. Form dapat dibuka sebagai halaman, dialog,
atau bottom sheet selama alurnya mudah dipahami.

### 3.1 User flow utama

**A. Login**

``` text
Buka aplikasi
    |
Periksa sesi login
    |
    +-- Sudah login ------> Dashboard
    |
    +-- Belum login ------> Login / Register
                                  |
                            Autentikasi berhasil
                                  |
                              Dashboard
```

**B. Mengelola pelanggan**

``` text
Dashboard
    |
Daftar Pelanggan
    |
Tambah / Pilih Pelanggan
    |
Simpan atau Ubah Data
    |
Daftar Pelanggan diperbarui
```

**C. Mencatat utang**

``` text
Daftar Pelanggan
    |
Pilih Pelanggan
    |
Tambah Utang
    |
Isi nominal, deskripsi, dan jatuh tempo
    |
Validasi
    |
Simpan
    |
Detail Utang
```

**D. Mencatat pembayaran**

``` text
Daftar Utang
    |
Pilih Transaksi
    |
Detail Utang
    |
Catat Pembayaran
    |
Masukkan nominal pembayaran
    |
Validasi nominal
    |
Simpan Pembayaran
    |
Hitung Sisa Utang dan Perbarui Status
```

**E. Pengingat jatuh tempo**

``` text
Transaksi utang memiliki tanggal jatuh tempo
    |
Aplikasi menjadwalkan pengingat
    |
Notifikasi ditampilkan kepada pemilik warung
    |
Pemilik membuka detail transaksi
```

Pengingat hanya berlaku untuk transaksi yang belum lunas. Implementasi
notifikasi harus memenuhi ketentuan fitur perangkat pada brief dan
memperhatikan izin notifikasi Android.

## 4. Aturan Bisnis

Aturan berikut wajib diterapkan agar pencatatan keuangan konsisten.

  -----------------------------------------------------------------------
  ID                                  Aturan
  ----------------------------------- -----------------------------------
  BR-01                               Satu akun hanya mengelola data satu
                                      warung.

  BR-02                               Pelanggan tidak memiliki akun
                                      aplikasi.

  BR-03                               Satu pelanggan dapat memiliki
                                      banyak transaksi utang.

  BR-04                               Satu transaksi utang dapat memiliki
                                      beberapa pembayaran.

  BR-05                               Nominal utang harus lebih besar
                                      dari nol.

  BR-06                               Nominal pembayaran harus lebih
                                      besar dari nol.

  BR-07                               Pembayaran tidak boleh melebihi
                                      sisa utang.

  BR-08                               Transaksi yang sudah lunas tidak
                                      menerima pembayaran tambahan.

  BR-09                               Setiap pembayaran disimpan sebagai
                                      riwayat tersendiri.

  BR-10                               Pengingat tidak berlaku untuk
                                      transaksi yang sudah lunas.

  BR-11                               Pengguna hanya boleh mengakses data
                                      miliknya sendiri.

  BR-12                               Penghapusan data harus melalui
                                      konfirmasi. Riwayat transaksi yang
                                      sudah memiliki pembayaran tidak
                                      boleh hilang tanpa mekanisme
                                      pembatalan atau arsip.
  -----------------------------------------------------------------------

### 4.1 Perhitungan sisa utang

``` text
Sisa Utang = Total Utang - Total Pembayaran
```

Contoh:

  Keterangan                   Nominal
  -------------------- ---------------
  Total utang                Rp500.000
  Pembayaran pertama         Rp100.000
  Pembayaran kedua           Rp150.000
  Total pembayaran           Rp250.000
  **Sisa utang**         **Rp250.000**

Status transaksi:

-   **Belum dibayar:** belum ada pembayaran.
-   **Belum lunas:** sudah ada pembayaran, tetapi masih ada sisa utang.
-   **Lunas:** sisa utang sama dengan nol.
-   **Terlambat:** tanggal jatuh tempo telah lewat dan masih ada sisa
    utang.

Status terlambat merupakan kondisi jatuh tempo. Informasi pembayaran
tetap dapat ditampilkan, misalnya transaksi sudah dicicil tetapi masih
terlambat.

## 5. Ketentuan Teknis Wajib

Seluruh poin berikut harus dipenuhi karena tercantum dalam brief tugas
akhir.

  -----------------------------------------------------------------------
  No.                     Ketentuan brief         Implementasi PIUTANG
  ----------------------- ----------------------- -----------------------
  1                       Flutter dan Dart, dapat Aplikasi Android dibuat
                          dibuild menjadi APK     menggunakan Flutter dan
                          rilis                   Dart.

  2                       State management        Menggunakan GetX
                          menggunakan GetX        Controller, Binding,
                                                  dan Route.

  3                       Data jarak jauh melalui Menggunakan Cloud
                          REST API atau Firebase  Firestore untuk data
                          Firestore, dengan satu  pelanggan atau
                          alur CRUD lengkap       transaksi dengan alur
                                                  Create, Read, Update,
                                                  dan Delete yang dapat
                                                  didemonstrasikan.

  4                       Penyimpanan lokal       Menggunakan SQLite agar
                          menggunakan SQLite atau data inti yang sudah
                          penyimpanan lokal       tersimpan dapat dibuka
                          setara                  tanpa koneksi internet.

  5                       Autentikasi dengan sesi Menggunakan Firebase
                          yang bertahan setelah   Authentication.
                          aplikasi ditutup        

  6                       Minimal satu fitur      Menggunakan fitur
                          perangkat: kamera, GPS, notifikasi pengingat
                          sensor, atau push       jatuh tempo.
                          notification            
  -----------------------------------------------------------------------

**Catatan penting mengenai notifikasi:** Brief menyebut push
notification sebagai salah satu contoh fitur perangkat. Sebelum
implementasi, kelompok perlu memastikan kepada dosen apakah notifikasi
lokal terjadwal diterima. Jika dosen mensyaratkan push notification
secara khusus, gunakan Firebase Cloud Messaging dan mekanisme pengiriman
yang sesuai.

### 5.1 Struktur kode

Kode harus dipisahkan berdasarkan tanggung jawabnya:

-   **View:** menampilkan antarmuka.
-   **Controller:** mengelola state dan alur tindakan pengguna
    menggunakan GetX.
-   **Model:** merepresentasikan struktur data.
-   **Service:** menangani Firebase, SQLite, autentikasi, dan
    notifikasi.
-   **Binding dan Route:** mengatur dependency dan navigasi GetX.

Logika bisnis dan query database tidak boleh diletakkan langsung di
dalam widget View.

Contoh struktur folder sederhana:

``` text
lib/
├── main.dart
├── app/
│   ├── routes/
│   └── bindings/
├── models/
├── services/
│   ├── auth_service.dart
│   ├── firestore_service.dart
│   ├── database_service.dart
│   └── notification_service.dart
├── controllers/
└── views/
    ├── auth/
    ├── dashboard/
    ├── customers/
    ├── debts/
    └── profile/
```

### 5.2 Penyimpanan data

PIUTANG menggunakan dua jenis penyimpanan:

-   **SQLite:** menyimpan data di perangkat agar data inti dapat diakses
    ketika offline.
-   **Cloud Firestore:** menyimpan data remote dan memenuhi kebutuhan
    CRUD online.

Implementasi awal dibuat sesederhana mungkin. Data yang dibuat atau
diubah secara offline perlu ditandai agar dapat dikirim ke Firestore
ketika koneksi kembali tersedia. Pengiriman ulang tidak boleh membuat
data duplikat.

Kelompok tidak perlu membangun sinkronisasi realtime atau dukungan
banyak perangkat. Namun, status sinkronisasi dan kegagalan pengiriman
harus ditangani dengan jelas.

## 6. Rancangan Data

Gunakan empat entitas utama berikut.

### 6.1 Users

  Field   Tipe     Keterangan
  ------- -------- ----------------------------------
  id      String   UID dari Firebase Authentication
  name    String   Nama pemilik
  email   String   Email akun

Password dikelola Firebase Authentication dan tidak disimpan sebagai
teks biasa di database aplikasi.

### 6.2 Customers

  Field     Tipe     Keterangan
  --------- -------- -------------------------
  id        String   ID pelanggan
  user_id   String   Pemilik data
  name      String   Nama pelanggan
  phone     String   Nomor telepon, opsional

### 6.3 Debts

  Field              Tipe      Keterangan
  ------------------ --------- ----------------------------
  id                 String    ID transaksi utang
  user_id            String    Pemilik data
  customer_id        String    Pelanggan terkait
  description        String    Deskripsi utang
  total_amount       Integer   Nominal utang dalam Rupiah
  transaction_date   Date      Tanggal transaksi
  due_date           Date      Tanggal jatuh tempo

### 6.4 Payments

  Field          Tipe      Keterangan
  -------------- --------- -------------------------
  id             String    ID pembayaran
  user_id        String    Pemilik data
  debt_id        String    Transaksi utang terkait
  amount         Integer   Nominal pembayaran
  payment_date   Date      Tanggal pembayaran

### 6.5 Relasi data

``` text
Users
  |
  +---- Customers
  |        |
  |        +---- Debts
  |                |
  |                +---- Payments
  |
  +---- Debts
  |
  +---- Payments
```

Setiap pelanggan, transaksi, dan pembayaran harus terhubung dengan
pemilik data (`user_id`). Gunakan ID unik untuk setiap record. Nominal
Rupiah disimpan sebagai Integer agar perhitungan tidak mengalami masalah
presisi desimal.

## 7. Validasi dan Penanganan Error

Aplikasi minimal harus menangani kondisi berikut:

  -----------------------------------------------------------------------
  Kondisi                             Respons aplikasi
  ----------------------------------- -----------------------------------
  Nama pelanggan kosong               Menolak penyimpanan dan menampilkan
                                      validasi.

  Nominal utang kosong, nol, atau     Menolak penyimpanan.
  negatif                             

  Nominal pembayaran kosong, nol,     Menolak penyimpanan.
  atau negatif                        

  Pembayaran melebihi sisa utang      Menolak pembayaran dan menampilkan
                                      pesan.

  Transaksi sudah lunas               Menolak pembayaran tambahan.

  Data belum tersedia                 Menampilkan empty state.

  Data sedang dimuat                  Menampilkan loading.

  Koneksi gagal                       Menampilkan pesan dan menggunakan
                                      data lokal jika tersedia.

  Sinkronisasi gagal                  Menandai data belum tersinkronisasi
                                      dan menyediakan percobaan ulang.

  Login gagal                         Menampilkan pesan kesalahan
                                      autentikasi.

  Penyimpanan berhasil                Menampilkan konfirmasi
                                      keberhasilan.
  -----------------------------------------------------------------------

Setiap halaman yang mengambil atau menyimpan data harus memperhatikan
tiga keadaan UI utama: **loading, empty, dan error**.

## 8. Batasan Aplikasi

Agar pengerjaan tetap sederhana dan realistis, batasan PIUTANG adalah:

1.  Hanya digunakan oleh pemilik satu warung.
2.  Pelanggan tidak memiliki akun atau akses login.
3.  Tidak menyediakan sistem kasir, katalog produk, atau manajemen stok.
4.  Tidak memproses pembayaran uang secara digital.
5.  Pembayaran hanya dicatat oleh pemilik warung.
6.  Tidak menyediakan payment gateway atau integrasi perbankan.
7.  Tidak menyediakan multi-user atau multi-warung.
8.  Pengingat ditujukan kepada pemilik warung, bukan penagihan otomatis
    kepada pelanggan.
9.  Laporan dibatasi pada ringkasan piutang dan riwayat transaksi.
10. Aplikasi ditargetkan untuk Android.

## 9. Kriteria Keberhasilan

Aplikasi PIUTANG dinyatakan memenuhi kebutuhan apabila:

-   [ ] Pengguna dapat registrasi, login, dan logout.
-   [ ] Sesi login tetap tersedia setelah aplikasi ditutup dan dibuka
    kembali.
-   [ ] Pengguna dapat melakukan CRUD pelanggan.
-   [ ] Pengguna dapat mencatat transaksi utang.
-   [ ] Pengguna dapat mencatat pembayaran cicilan.
-   [ ] Sisa utang dihitung dengan benar.
-   [ ] Riwayat transaksi dan pembayaran dapat dilihat.
-   [ ] Pengingat jatuh tempo berfungsi sesuai mekanisme yang
    disepakati.
-   [ ] Data remote tersimpan di Firestore.
-   [ ] Data inti tersedia di SQLite dan dapat dibuka tanpa internet.
-   [ ] Aplikasi menggunakan GetX Controller, Binding, dan Route.
-   [ ] Terdapat minimal lima halaman fungsional.
-   [ ] Validasi form, loading, empty state, dan error handling
    tersedia.
-   [ ] Aplikasi dapat dibuild menjadi APK dan dijalankan pada perangkat
    atau emulator Android.
-   [ ] Struktur kode memisahkan Model, Controller, View, dan Service.

## 10. Prioritas Pengerjaan

Kerjakan fitur berdasarkan urutan berikut. Jangan mulai fitur tambahan
sebelum fitur wajib selesai dan diuji.

1.  **Setup proyek:** Flutter, struktur folder, GetX, dan navigasi.
2.  **Firebase Authentication:** registrasi, login, logout, dan sesi
    pengguna.
3.  **Manajemen pelanggan:** model dan CRUD pelanggan.
4.  **Transaksi utang:** pencatatan utang dan detail transaksi.
5.  **Pembayaran:** cicilan, perhitungan sisa utang, dan riwayat
    pembayaran.
6.  **Penyimpanan:** integrasi Firestore dan SQLite.
7.  **Fitur perangkat:** pengingat jatuh tempo sesuai ketentuan dosen.
8.  **Dashboard dan penyempurnaan UI:** ringkasan piutang serta keadaan
    loading, empty, dan error.
9.  **Pengujian dan APK:** uji alur utama, kondisi gagal, offline, dan
    build APK rilis.

## 11. Ketentuan Kolaborasi dan Pengumpulan

Mengacu pada brief tugas akhir:

-   Gunakan Git dan GitHub untuk mengelola kode.
-   Riwayat commit harus menunjukkan kontribusi seluruh anggota.
-   Setiap anggota harus memahami dan mampu menjelaskan bagian kode yang
    dikerjakan.
-   Penggunaan package pihak ketiga atau bantuan AI diperbolehkan selama
    sumbernya dicatat dalam laporan.

Luaran yang disiapkan:

  -----------------------------------------------------------------------
  Luaran                              Ketentuan
  ----------------------------------- -----------------------------------
  Aplikasi                            APK rilis dengan fitur wajib
                                      berjalan

  Repositori                          Kode sumber, README, cara
                                      menjalankan, dan riwayat commit

  Laporan                             PDF maksimal 10 halaman yang memuat
                                      latar belakang, pengguna, fitur,
                                      UI, arsitektur, skema data,
                                      pengujian, dan sumber

  Video demo                          Durasi 3--5 menit, memperlihatkan
                                      alur dari login sampai fitur inti
  -----------------------------------------------------------------------

## 12. Prinsip Pengembangan

1.  **Sederhana tetapi berfungsi:** utamakan penyelesaian fitur wajib
    daripada menambah fitur.
2.  **Riwayat transaksi harus terjaga:** setiap utang dan pembayaran
    disimpan sebagai catatan tersendiri.
3.  **Perhitungan harus akurat:** sisa utang berasal dari total utang
    dikurangi seluruh pembayaran.
4.  **Data pengguna harus terpisah:** pengguna tidak boleh mengakses
    data milik akun lain.
5.  **Offline tetap diperhatikan:** data inti yang telah tersimpan lokal
    harus dapat dibuka tanpa internet.
6.  **Kode harus dapat dijelaskan:** setiap anggota memahami
    kontribusinya.
7.  **Fitur tambahan adalah opsional:** jangan mengorbankan stabilitas
    fitur wajib demi fitur tambahan.

------------------------------------------------------------------------

**Dokumen ini merupakan acuan utama pengembangan PIUTANG versi 2.0.**
Perubahan ruang lingkup atau ketentuan harus disepakati seluruh anggota
kelompok dan dicatat agar rancangan, implementasi, serta pengujian tetap
konsisten.
