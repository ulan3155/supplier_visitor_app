# PosGate — Aplikasi Keamanan Kunjungan Pos Security (Flutter Android + Web)

Aplikasi pencatatan keamanan kunjungan tamu/vendor/kurir di Pos Security berbasis **Full Flutter (Android + Web)**, dilengkapi:
- **Check-in Pengunjung** (identitas pengunjung, instansi/perusahaan, keperluan kunjungan, tujuan/menemui, jaminan tanda pengenal KTP/SIM/Paspor/KITAS/ID Card/lainnya, plat kendaraan, foto bukti opsional, validasi wajib *Data lengkap?*).
- **Master Data Visitor** (simpan data tanda pengenal KTP/SIM/Paspor/lainnya, no. HP aktif, kendaraan yang dipakai, status Aktif/Blacklist/Nonaktif, pemisahan foto jangka panjang & jangka pendek, serta hak akses khusus Supervisor/Admin).
- **Master Kartu VISITOR Anti-Duplikat + QR Code (`VIS-01` s/d `VIS-20`)** + **Cetak PDF Kartu VISITOR QR** siap pakai.
- **Scan QR Pengembalian (Check-out)** untuk mempercepat serah terima kartu VISITOR & pengembalian KTP jaminan.
- **Dashboard & Riwayat Real-Time** dengan indikator **Overstay** (lewat batas jam atau beda hari).
- **Laporan Keamanan Kunjungan** lengkap dengan filter periode/status serta **Print / Export PDF**.
- **Multi-Role (`Petugas Security` vs `Admin / Supervisor`)** + **Dual Theme (`Light Industrial` & `Dark Shift`)**.
- **Arsitektur Hybrid**: Firebase-first (Firebase Auth + Cloud Firestore + `firestore.rules`) dengan adapter **Supabase Postgres & Supabase Storage** (`supabase/schema.sql`) yang siap aktif lewat `--dart-define`.

---

## 1. Menghubungkan Firebase (`supplier-visitor-app`, Akun Google Kedua)

Jika Firebase CLI sudah login ke akun lain, tambahkan akun Google kedua pemilik `supplier-visitor-app` tanpa menghapus akun utama:

```powershell
npx -y firebase-tools@latest login:add
npx -y firebase-tools@latest login:use <email-akun-kedua>
```

Generate konfigurasi Android & Web (`lib/firebase_options.dart` + `android/app/google-services.json`):

```powershell
flutterfire configure --project=supplier-visitor-app --platforms=android,web
```

Deploy autentikasi (Email/Password) dan Firestore Security Rules + Indexes:

```powershell
npx -y firebase-tools@latest deploy --only auth,firestore --project supplier-visitor-app
```

> **Menjadikan akun pertama sebagai Admin:** Daftar akun pertama lewat tombol *Daftar petugas baru* di aplikasi (otomatis dibuat dengan role `security`), lalu ubah field `role` pada dokumen `users/{uid}` di Firebase Console Firestore menjadi `"admin"`. Setelah itu, Admin dapat menambah petugas lain & men-seed kartu `VIS-01` s/d `VIS-20` langsung dari aplikasi.

---

## 2. Menghubungkan Supabase Postgres & Storage (Tahap Berikutnya)

1. Jalankan skrip SQL di [supabase/schema.sql](supabase/schema.sql) pada SQL Editor project Supabase Anda (membuat tabel `kartu_visitor`, `kunjungan`, RPC atomik check-in/check-out, RLS, dan private bucket `visit-evidence`).
2. Aktifkan **Third-Party Auth → Firebase Auth** di Supabase Dashboard dengan Firebase Project ID `supplier-visitor-app`.
3. Jalankan Flutter dengan `--dart-define`:

```powershell
# Foto bukti ke Supabase Storage (data kunjungan tetap di Firestore):
flutter run -d chrome --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key

# Penuh: data kunjungan & kartu di Supabase Postgres + foto di Supabase Storage (akun tetap Firebase Auth):
flutter run -d chrome --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key --dart-define=USE_SUPABASE_DB=true
```

---

## 3. Build Release

```powershell
# Web
flutter build web --release

# Android APK
flutter build apk --release
```
