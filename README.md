# SiKong — Aplikasi Budidaya Singkong (V1 Offline-First)

Aplikasi Android berbahasa Indonesia untuk membantu petani dan kelompok tani mengelola budidaya singkong secara **100% offline**, dengan struktur data yang sudah disiapkan untuk sinkronisasi **Supabase** dan **AI deteksi penyakit (TFLite)** pada V2.

## Fitur V1

1. **Profil Petani & Multi-Petak / Multi-Siklus**:
   - Satu petani bisa mencatat banyak petak kebun (luas, jenis tanah, pH opsional) dan banyak siklus tanam antar musim.
2. **Jadwal Tanam Otomatis & Notifikasi Lokal**:
   - Otomatis membuat jadwal dari `H-14` (olah lahan & dolomit) sampai panen `8–10 bulan` berdasarkan tanggal tanam, lengkap dengan pengingat notifikasi lokal Android.
3. **Kalkulator Bibit Stek & Pupuk Dinamis**:
   - Menghitung otomatis jumlah stek (+ cadangan sulam 5–10%), Urea, SP-36, KCl, Dolomit (menyesuaikan pH tanah), pupuk kandang, dan estimasi panen.
4. **Catatan Biaya, Panen, Untung-Rugi & Bagikan ke WhatsApp**:
   - Menghitung modal, pemasukan, untung/rugi bersih, dan modal per kg.
   - Dilengkapi tombol **Bagikan Laporan ke WhatsApp** untuk diskusi kelompok tani + ekspor CSV & backup JSON.
5. **Diagnosa Hama/Penyakit & Tabungan Foto AI (V2)**:
   - Diagnosa awal berbasis checklist gejala (tungau merah, kutu putih, hawar bakteri, busuk akar, virus mosaik, babi hutan/tikus) beserta langkah penanganan.
   - Dilengkapi kamera/galeri untuk menyimpan foto tanaman bermasalah secara lokal dengan label sebagai bahan latih AI V2.
6. **Panduan Budidaya & Pengurangan HCN (Offline)**:
   - Panduan lahan ultisol/masam, seleksi stek, pemilihan varietas (keripik vs jual mentah), serta cara aman mengolah singkong untuk pakan ternak.

---

## Cara Build APK di GitHub Actions (Tanpa Install Android Studio)

1. Buka [GitHub](https://github.com) lalu buat repository baru (misalnya `sikong`, boleh **Private** atau **Public**).
2. Upload seluruh isi folder `sikong` ini ke branch `main` di repository GitHub tersebut:
   - **Cara termudah lewat browser**: buka repo baru → klik **uploading an existing file** → seret seluruh isi folder proyek (pastikan folder `.github/workflows/build-apk.yml` ikut terupload; atau gunakan **GitHub Desktop** agar folder tersembunyi `.github` otomatis ikut terupload).
3. Setelah masuk ke branch `main`, buka tab **Actions** di repository GitHub Anda.
4. Workflow **Build SiKong Android APK** akan berjalan otomatis (atau klik **Run workflow** secara manual).
5. Tunggu ~4–6 menit sampai centang hijau, lalu buka hasil run tersebut dan unduh file **`SiKong-v1.0.0-release-apk`** di bagian **Artifacts**.
6. Ekstrak file `.zip` tersebut untuk mendapatkan **`SiKong-v1.0.0-release.apk`**, kirim ke HP Android, lalu install (izinkan *"Install dari sumber tidak dikenal"* bila diminta).

---

## Roadmap Lanjutan (V2 & V3)

- **V2**: Login & sinkronisasi cloud Supabase (skema UUID + `updated_at` + `sync_status` sudah siap sejak V1), upload foto berlabel, dan diagnosa foto *on-device* dengan TensorFlow Lite.
- **V3**: Info harga pembeli, prakiraan cuaca, modul hitungan usaha olahan keripik/pakan, dan forum tanya penyuluh (PPL).
