# MoneyDaily

Aplikasi pencatatan keuangan pribadi berbasis **Flutter** dan **SQLite** yang dirancang khusus untuk penggunaan harian di smartphone Android. Sepenuhnya **offline**, tanpa login/registrasi, berbahasa Indonesia, menggunakan mata uang **Rupiah (Rp)** dan zona waktu **WIB (UTC+7)**.

---

## Fitur Utama

1. **Dashboard Utama**
   - Total saldo saat ini (dihitung otomatis dari saldo awal + seluruh pemasukan − seluruh pengeluaran).
   - Ringkasan pemasukan, pengeluaran, dan pendapatan bersih untuk **Hari Ini** dan **Bulan Ini**.
   - Pilihan periode fleksibel: **Hari ini**, **Kemarin**, **Minggu ini**, **Bulan ini**, **Tahun ini**, dan **Rentang tanggal khusus**.
   - Rata-rata pendapatan bersih per hari sesuai periode terpilih.
   - Grafik perkembangan pemasukan & pengeluaran berbasis data asli database.
   - Daftar transaksi terbaru yang langsung diperbarui setiap ada perubahan.

2. **Pencatatan Pemasukan & Pengeluaran Cepat**
   - Input nominal dengan pemisah ribuan otomatis (`Rp150.000`) dan tombol tambah cepat (`+10rb`, `+20rb`, `+50rb`, `+100rb`).
   - 8 kategori pemasukan bawaan dan 12 kategori pengeluaran bawaan.
   - Kelola kategori sendiri: tambah, ubah nama/ikon, dan hapus (transaksi pada kategori yang dihapus otomatis dipindahkan ke kategori *lainnya* agar data tidak hilang).
   - Mendukung pencatatan tanggal sebelumnya, waktu WIB, metode pembayaran/penerimaan, dan catatan tambahan.
   - Proteksi tombol ganda (*double-submit guard*) agar transaksi tidak terduplikasi.

3. **Riwayat Transaksi**
   - Dikelompokkan per tanggal WIB lengkap dengan ringkasan pemasukan, pengeluaran, dan pendapatan bersih tiap hari.
   - Pencarian berdasarkan kategori, catatan, metode, atau nominal.
   - Filter berdasarkan jenis transaksi, multi-kategori, dan rentang tanggal.
   - Detail transaksi, edit transaksi, dan hapus transaksi dengan dialog konfirmasi.

4. **Laporan & Statistik**
   - Perbandingan pemasukan, pengeluaran, dan pendapatan bersih dengan periode sebelumnya.
   - Grafik pemasukan & pengeluaran harian, grafik perbandingan bulanan (6 bulan terakhir), grafik tren pendapatan bersih, dan diagram lingkaran pengeluaran per kategori.
   - Ringkasan analisis: rata-rata harian, hari dengan pemasukan tertinggi, jumlah hari berpemasukan, dan kategori pengeluaran terbesar.

5. **Target Keuangan & Anggaran (Opsional)**
   - Target pendapatan harian, target pendapatan bulanan, batas pengeluaran bulanan, target tabungan, dan anggaran bulanan per kategori.
   - Menampilkan persentase pencapaian serta sisa nominal yang diperlukan.

6. **Kalender Keuangan Interaktif**
   - Indikator warna harian: **Hijau** (pemasukan > pengeluaran), **Merah** (pengeluaran > pemasukan), **Abu-abu** (kosong atau seimbang).
   - Ketuk tanggal mana pun untuk melihat ringkasan dan daftar transaksi hari tersebut, atau langsung mencatat transaksi pada tanggal itu.

7. **Backup, Ekspor & Keamanan Data**
   - Penyimpanan permanen lokal menggunakan SQLite.
   - Backup & Restore penuh dalam format JSON tervalidasi.
   - Ekspor data ke **CSV** (siap buka di Excel) dan laporan ringkas ke **PDF**.
   - Kunci **PIN 6 digit** (disimpan dengan hash SHA-256 + salt) serta **autentikasi biometrik** opsional.
   - Pengaturan saldo awal & penghapusan seluruh data dengan konfirmasi berlapis.
   - Mendukung **Light Mode**, **Dark Mode**, dan **Ikuti Sistem**.

---

## Struktur Proyek

```text
lib/
├── core/
│   ├── theme/
│   │   ├── app_colors.dart        # Palet warna Navy, Hijau, Merah, Netral (Light & Dark)
│   │   ├── app_theme.dart         # Tema Material 3, spacing scale, font Plus Jakarta Sans
│   │   └── category_icons.dart    # Pemetaan ikon kategori dan metode pembayaran
│   └── utils/
│       ├── formatters.dart        # Format Rupiah, input pemisah ribuan, format tanggal Indonesia
│       ├── period.dart            # Definisi periode (hari ini, minggu ini, bulan ini, khusus)
│       └── wib_time.dart          # Utilitas zona waktu WIB (UTC+7) independen dari perangkat
├── data/
│   ├── db/
│   │   └── app_database.dart      # Skema SQLite (categories, transactions, budgets, settings)
│   ├── models/
│   │   ├── app_settings.dart      # Model pengaturan aplikasi & target
│   │   ├── category.dart          # Model kategori & seed kategori bawaan
│   │   └── transaction.dart       # Model transaksi & daftar metode pembayaran
│   └── repositories/
│       └── repositories.dart      # Repository SQLite (Transaction, Category, Budget, Settings)
├── services/
│   ├── backup_service.dart        # Backup JSON, validasi & restore atomik, reset data
│   ├── export_service.dart        # Ekspor CSV (UTF-8 BOM) dan laporan PDF
│   ├── finance_calculator.dart    # Perhitungan saldo, ringkasan, tren, dan statistik murni
│   └── security_service.dart      # Hash/verifikasi PIN SHA-256 dan local_auth biometrik
├── state/
│   └── app_state.dart             # ChangeNotifier terpusat untuk sinkronisasi otomatis seluruh layar
├── widgets/
│   ├── empty_state.dart           # Komponen empty state & section header
│   ├── period_selector.dart       # Pilihan periode horizontal + date range picker
│   ├── transaction_detail_sheet.dart # Bottom sheet detail, edit, dan hapus transaksi
│   └── transaction_tile.dart      # Item daftar transaksi
├── features/
│   ├── calendar/                  # Kalender keuangan interaktif
│   ├── categories/                # Manajemen kategori pemasukan & pengeluaran
│   ├── dashboard/                 # Beranda utama
│   ├── goals/                     # Target keuangan & anggaran per kategori
│   ├── history/                   # Riwayat, pencarian & filter transaksi
│   ├── security/                  # Layar kunci & pengaturan PIN/biometrik
│   ├── settings/                  # Pengaturan, backup/restore, ekspor, tema, reset
│   ├── shell/                     # Bottom navigation 5 slot & auto-lock lifecycle
│   ├── statistics/                # Laporan, grafik & analisis keuangan
│   └── transactions/              # Form tambah & edit transaksi
└── main.dart
```

---

## Cara Menjalankan & Build Ulang

### Prasyarat
- Flutter SDK `>= 3.40` (Dart `>= 3.10`)
- Android SDK (platform 34+, build-tools) & JDK 17+

### 1. Pasang Dependensi
```bash
flutter pub get
```

### 2. Jalankan di Perangkat / Emulator Android
```bash
flutter run
```

### 3. Analisis Kode & Pengujian
```bash
dart analyze
flutter test
```

### 4. Build APK Release
```bash
flutter build apk --release
```
Hasil file APK akan tersimpan di:
```text
build/app/outputs/flutter-apk/app-release.apk
```

---

## Panduan Instalasi APK di Smartphone Android

1. Salin file `app-release.apk` ke penyimpanan internal smartphone Android (via kabel USB, Google Drive, atau WhatsApp).
2. Buka aplikasi **File Manager / Pengelola File** di HP Android dan ketuk `app-release.apk`.
3. Jika muncul peringatan keamanan *"Instal aplikasi tidak dikenal"*, pilih **Pengaturan** lalu aktifkan **Izinkan dari sumber ini** untuk File Manager.
4. Kembali dan ketuk **Instal**, lalu tunggu hingga selesai.
5. Buka **MoneyDaily** — aplikasi siap digunakan langsung secara offline tanpa akun.
