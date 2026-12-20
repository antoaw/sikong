# Catatan Perubahan UbiTrack (CHANGELOG)

## [1.7.0+9] — 12 Template Excel + Impor ZIP Foto, Tracker 7 Tahap Utuh (0%–100%), Multi-Lahan & Panduan Singkat

- **12 Template Excel & Impor Lengkap (`Semua_Template_UbiTrack.zip`)**:
  - Memperluas template dari 5 menjadi **12 jenis**: *Petak & Siklus (Multi-Lahan), Jadwal Kegiatan, Bedengan & Hasil Panen (kolom tanggal tanam, detail pupuk, panen kg, harga jual/kg & catatan), Pengamatan Hama & Dataset Foto, Transaksi Keuangan, Panen, Inventaris, Stok Bibit, Harga Pembeli/Tengkulak, Anggota Kelompok Tani*, serta simulasi multi-skenario **Kalkulator Bibit/Pupuk/HOK** dan **Simulasi Olahan Bisnis** (lengkap dengan ekspor tabel perbandingan ke `.xlsx`).
  - **Impor 1 File `.zip` (Excel + Banyak Foto & Keterangan)**: Mendukung kolom `nama_file_foto` & `keterangan_foto` (pisahkan banyak foto dengan `;`) pada Hama/Dataset, Bedengan, Inventaris, Transaksi, dan Panen — foto otomatis disimpan dan langsung masuk ke Dataset & Laporan PDF.
  - **Tombol Pintasan Excel Langsung di Tiap Layar** + tombol **"Unduh Semua 12 Template (.zip)"**.
- **Alur Progres Budidaya Utuh 7 Tahap (0%–100%)**:
  - Menampilkan total persentase musim tanam sekaligus persentase per tahap (*1. Olah Lahan 15%, 2. Bibit & Bedengan 15%, 3. Penanaman & Sulam 15%, 4. Pemupukan 15%, 5. Perawatan & Hama 15%, 6. Panen 15%, 7. Penjualan & Tutup Buku 10%*) di Beranda (bisa diketuk menuju layar terkait) dan ikut tercetak di Laporan PDF.
- **Peningkatan Multi-Lahan**:
  - Pemilih cepat lahan di atas layar *Jadwal, Bedengan, Transaksi, dan Panen*.
  - Filter **Semua Lahan vs Lahan Aktif** serta kartu **Perbandingan Antar Lahan** (luas, biaya, panen kg, ton/ha, laba bersih) di Beranda.
  - Kolom opsional `nama_petak_atau_siklus` di template Excel untuk impor lintas beberapa lahan sekaligus.
- **Panduan Singkat per Fitur**:
  - Kartu **"Cara Pakai Singkat"** yang dapat dilipat/tutup di bagian atas layar utama (*Petak, Bedengan, Kalkulator, Simulasi Olahan, Hama/Dataset, Laporan & Cetak, Template & Impor*), serta pembaruan `help_id.json` (14 FAQ) & Panduan PDF.

---

## [1.6.1+8] — Rebranding ke UbiTrack & Dukungan Laptop Windows (`.exe`)

- **Nama Aplikasi Baru (`UbiTrack`)**: Perubahan nama aplikasi secara menyeluruh ke **UbiTrack** pada HP Android (`UbiTrack-v1.6.1-release.apk`) maupun Laptop Windows (`UbiTrack-v1.6.1-windows.zip` / `UbiTrack.exe`) sambil mempertahankan ikon aplikasi yang sama serta kompatibilitas penuh dengan database & file cadangan lama.
- **Versi Laptop Windows (100% Offline)**:
  - Integrasi `sqflite_common_ffi` + `sqlite3_flutter_libs` untuk database SQLite lokal desktop (`Documents\UbiTrack\sikong_v1.db`).
  - Penyesuaian aman notifikasi, kamera SCAN (mode pilih foto dari folder komputer + cek kualitas otomatis), cetak/pratinjau PDF, serta simpan otomatis PDF/Excel/ZIP ke folder **Downloads** dengan pembuka File Explorer.
  - Kompatibel tukar-menukar cadangan `.zip` lintas perangkat (HP Android ↔ Laptop Windows).
- **Build Otomatis Multi-Platform CI**: GitHub Actions kini otomatis merilis **Android APK** (`ubuntu-latest`) sekaligus **Windows Portable ZIP (`UbiTrack.exe`)** (`windows-latest`) di halaman GitHub Releases yang sama.

---

## [1.6.0+7] — Navigasi 5 Menu + SCAN, Diagram Donut, Pratinjau & Cetak PDF, Bantuan, Glosarium, Template Excel & Kamera SCAN Tahap A

### Fase 9 — Navigasi & Tata Letak Ramah Petani (Tanpa Mengurangi Fitur)
- **Menu Bawah 5 Tombol**: `Beranda | Kebun | SCAN (tombol tengah besar & menonjol) | Uang | Lainnya` dengan area sentuh minimal 48dp, ikon selalu disertai teks, serta perilaku tombol kembali Android kembali ke Beranda.
- **Pengelompokan Ulang Layar**:
  - **Kebun**: Tab atas `Jadwal`, `Bedengan`, `Petak`, dan `Hitung Kebutuhan` (kalkulator bibit, pupuk & HOK).
  - **Uang**: Tab atas `Transaksi`, `Panen`, `Inventaris`, `Bibit`, dan `Simulasi & Harga`.
  - **Lainnya**: `Laporan dan Cetak`, `Cadangkan dan Pulihkan Data`, `Template dan Impor Data`, `Sinkronisasi Cloud`, `Panduan Penggunaan`, `Glosarium`, `Panduan Budidaya & Varietas`, `Kelompok Tani`, `Riwayat Aktivitas`, `Profil Petani dan Lahan`, dan `Pengaturan`.
- **Migrasi Aman SQLite v7**: Menambahkan kolom `status` (`pending`/`done`/`cancelled`) pada tabel `schedule_tasks` tanpa merusak data lama.

### Fase 10 — Diagram Lingkaran (Donut Chart) Progres Kegiatan & Biaya
- **Beranda ("Progres Kegiatan")**: Donut chart 4 status (`Selesai` hijau, `Terlambat` merah, `Belum dikerjakan` abu-abu, `Dibatalkan` kuning bila ada) dengan persentase di tengah. Menekan irisan atau baris legenda membuka daftar kegiatan status tersebut dengan tombol cepat **"Tandai selesai"** (tetap menghormati dialog konfirmasi tanggal Fase 1). Dilengkapi 5 bar progres tahap budidaya (`Olah Lahan`, `Tanam`, `Pemupukan`, `Penyiangan`, `Panen`) dan kondisi kosong ramah.
- **Donut di Layar Lain**: Versi ringkas di atas `Kebun > Jadwal`, donut **"Biaya per Kategori"** di `Uang > Transaksi`, serta donut progres foto dataset per kelas di `SCAN > Dataset Foto`.
- **PDF Ramah Hitam-Putih**: Menyertakan diagram donut Progres Kegiatan & Biaya pada Ringkasan PDF dengan kode legenda `[S]/[T]/[B]/[1..5]` + angka agar tetap terbaca jelas saat dicetak hitam-putih.

### Fase 11 — Pratinjau PDF, Cetak Printer & Pratinjau Excel
- **Layar "Buat Laporan"** (`Lainnya > Laporan dan Cetak`): 10 centang bagian laporan, opsi foto (`Ya/Tidak` + `Hemat/Standar`), rentang tanggal (`Semua`, `Bulan Ini`, `Pilih Sendiri`), dan ukuran kertas (`A4` bawaan atau `F4/Folio`). Pilihan terakhir otomatis disimpan.
- **Pratinjau PDF Layar Penuh**: Geser antar halaman, cubit untuk zoom, nomor halaman, indikator proses + tombol batal, serta 4 tombol: **Cetak** (dialog cetak Android), **Bagikan**, **Simpan** (`SiKong_Laporan_YYYYMMDD_HHmm.pdf` dengan penanganan izin aman), dan **Ubah Pengaturan**.
- **Penanganan Foto Banyak**: Jika foto > 20 pada kualitas standar, kualitas otomatis diturunkan ke Hemat dengan pemberitahuan agar memori HP tidak penuh.
- **Pratinjau Excel**: Menampilkan daftar 7 sheet beserta jumlah baris sebelum ekspor `.xlsx`.

### Fase 12 — Panduan Penggunaan Offline & Tur Pertama
- **Tur Pertama 5 Layar** yang dapat dilewati + tombol **"Ulangi Tur"** di `Lainnya > Panduan Penggunaan`.
- **Ikon `?`** di pojok kanan atas seluruh layar utama yang membuka panel bantuan kontekstual (fungsi layar, langkah bernomor, tips, dan tautan istilah Glosarium).
- **Pusat Bantuan** (`assets/help/help_id.json`, 100% offline): pencarian, bagian *"Mulai dari Awal"*, panduan per fitur, 11 Tanya Jawab (FAQ) lengkap, dan tombol **"Unduh Panduan PDF"** untuk kelompok tani.

### Fase 13 — Glosarium Istilah Pertanian & `GlossaryText`
- **Glosarium A-Z** (`assets/glossary/glossary_id.json`, 54 istilah dalam 5 kategori): pencarian tidak peka huruf besar-kecil & mendukung singkatan (`HOK`, `HST`, `pH`, `HCN`, `PPL`).
- **Widget `GlossaryText`**: Menandai istilah pertanian penting dengan garis bawah putus-putus di layar Jadwal, Kalkulator, Simulasi, Hama/SCAN, Bedengan, dan Laporan; mengetuknya menampilkan arti singkat, contoh, dan tombol **"Lihat di Glosarium"**.

### Fase 14 — Template Excel & Impor Data (`.xlsx` / `.csv`)
- **5 Jenis Data**: Inventaris, Bibit, Transaksi Keuangan, Bedengan, dan Panen di `Lainnya > Template dan Impor Data`.
- **Template 3-Sheet** (`Petunjuk`, `Data` dengan 2 baris `CONTOH` yang otomatis dilewati saat impor, dan `Pilihan`) lengkap dengan dropdown validasi Excel (`<dataValidations>`) dan format tanggal `DD/MM/YYYY`.
- **Impor Cerdas & Atomik**: Mendukung angka format Indonesia (`Rp 1.500.000`, `0,5`), validasi per baris dengan pesan bahasa Indonesia jelas, deteksi data ganda (lewati/tetap impor), tombol **"Unduh daftar error"** (`.xlsx`), simpan atomik dalam satu transaksi database, pencatatan di Riwayat Aktivitas, dan tombol **"Batalkan Impor Terakhir"**.

### Fase 15 — Layar Kamera SCAN Tahap A (Tanpa AI, Siap TFLite)
- **Kamera SCAN Layar Penuh**: Bingkai panduan sudut (corner brackets) + *"Arahkan ke bagian tanaman yang sakit"*, pemilih cepat bagian tanaman (`Daun`, `Batang`, `Akar/Umbi`, `Kebun`), tombol ambil foto besar, senter (flash), galeri, panduan foto, serta akses langsung ke `Diagnosa Gejala` & `Dataset Foto`.
- **Cek Kualitas Foto Otomatis**: Deteksi gelap, silau/terlalu terang, dan buram (varians Laplacian) sebelum simpan dengan pilihan **"Ulangi"** atau **"Tetap pakai"**.
- **Layar Hasil**: Pratinjau foto, **Label Manual** (tanpa label/persentase AI), centang gejala singkat (*"Ini hanya dugaan awal. Konfirmasi ke PPL."*), tombol Hubungi PPL, kompresi foto maksimal 1600 px, serta pelepasan `CameraController` saat keluar/latar belakang demi performa di HP spesifikasi rendah.
- **Arsitektur Siap Masa Depan**: Interface `PestDetector` dengan `RuleBasedDetector` (aktif) dan placeholder `TfliteDetector` (nonaktif, dikendalikan `AppConfig.aiModelEnabled = false`).

---

## [1.5.0+6] — Rilis Stabil Offline-First, Backup ZIP, Kalkulator Realistis & RLS Cloud

### Pemetaan Proyek (`docs/PROJECT_MAP.md`)
- Mendokumentasikan stack, versi, struktur folder, skema SQLite lokal, seluruh layar UI, dan lokasi modul utama.

### Fase 1 — Perbaikan Bug, Validasi Form & Hapus Data Uji
- **Jadwal Tanam**: Menambahkan konfirmasi saat menandai kegiatan selesai lebih awal dari tanggal rencana, serta menyimpan tanggal realisasi (`completed_at`) terpisah dari tanggal rencana (`due_date`).
- **Peringatan Stok Bibit**: Menampilkan peringatan non-blokir di form bedengan (`"Stok bibit X, kebutuhan bedengan Y. Kurang Z stek."`) bila total pokok melebihi stok bibit.
- **Nama Varietas Bersih**: Memisahkan catatan `"(cek PPL)"` dari nama varietas agar laporan/PDF bersih; ditampilkan hanya sebagai teks bantuan di form.
- **Anti-Teks Terpotong & Validasi**: Memperbaiki lebar dropdown/input dan menambahkan validasi bahasa Indonesia (harga, jumlah, dan luas tidak boleh negatif atau kosong).
- **Hapus Data Uji**: Menambahkan menu di **Profil & Pengaturan** dengan konfirmasi ganda (ketik `HAPUS`) + anjuran cadangkan data dulu; profil petani & akun login tetap aman.

### Fase 2 — Laporan PDF & Excel Profesional
- **PDF Bebas Karakter Kotak**: Menambahkan sanitizer ASCII (`ExportService.sanitizePdfText`) agar tidak ada simbol titik tengah/bullet/dash yang berubah menjadi kotak di font PDF standar.
- **Tabel Riwayat Aktivitas Rapi**: Lebar kolom proporsional agar kolom `Waktu` (`dd/MM/yyyy HH:mm`) satu baris dan `Kategori` (`INVENTARIS`, `BEDENGAN`) tidak terpotong.
- **Kelengkapan Isi PDF**: Menambahkan bagian **Estimasi vs Realisasi Panen**, **Status Bedengan** (*Sudah Panen* / *Belum Panen*), **Rekap Biaya per Kategori** (Bibit, Pupuk, Tenaga Kerja, Transportasi, Lainnya), serta **footer tanggal cetak, versi aplikasi, dan nomor halaman** di tiap halaman.
- **Opsi Foto PDF**: Maksimal 6 foto per halaman dengan caption jelas, dilengkapi dialog pilihan **Sertakan foto (Ya/Tidak)** dan **Kualitas foto (Hemat/Standar)**.
- **Excel 7 Sheet**: Sheet terpisah `Ringkasan`, `Keuangan`, `Inventaris`, `Bibit`, `Bedengan`, `Aktivitas`, dan `Hama` lengkap dengan header tebal berlatar hijau, lebar kolom otomatis, format mata uang Rupiah (`"Rp "#,##0`), dan tanggal Indonesia.
- **Nama File Otomatis**: `SiKong_Laporan_YYYYMMDD_HHmm.pdf` / `.xlsx`.

### Fase 3 — Cadangan & Pemulihan Data Lokal (`.zip`)
- **Cadangkan Data (`.zip`)**: Mengemas seluruh database + folder foto fisik menjadi satu file `SiKong_Backup_YYYYMMDD.zip` (murni Dart, 100% offline) dan langsung membuka share sheet Android (WhatsApp / Google Drive / HP).
- **Pulihkan Data**: Validasi format & versi skema, tampilkan ringkasan isi (jumlah petak, transaksi, bedengan, foto), lalu konfirmasi dengan pilihan **Gabungkan** atau **Timpa**.
- **Pengingat & Status Cadangan**: Banner otomatis di Beranda bila > 14 hari belum mencadangkan data baru, serta kartu status cadangan terakhir dan jumlah data yang belum dicadangkan.

### Fase 4 — Kalkulator & Simulasi Olahan Realistis
- **Kalkulator Bibit, Pupuk & HOK**: 3 skenario estimasi panen (**Konservatif 10–15**, **Normal 15–20**, **Optimis 20–25 ton/ha**, default Konservatif), jarak tanam dinamis, parameter dosis pupuk per ha dapat diubah, dan perkiraan tenaga kerja (**HOK**) untuk olah lahan, tanam, penyiangan, dan panen.
- **Simulasi Olahan**: Rincian biaya lengkap (upah kupas/iris/goreng/jemur, minyak goreng, kemasan, bahan bakar, perizinan PIRT), input hari kerja & upah tenaga sendiri (menampilkan laba sebelum & sesudah tenaga sendiri), risiko 10% tak laku, rendemen dapat diubah, **laba per jam kerja**, label **"Laba tertinggi menurut simulasi"**, peringatan uji skala kecil 50 kg, serta peringatan keamanan **HCN** pada pakan/silase.

### Fase 5 — Beranda, Panen, Bedengan & Notifikasi Offline
- **Beranda**: Kartu ringkasan lengkap (biaya, pemasukan, laba bersih, panen kg, nilai inventaris, nilai bibit, hama aktif), 3 tombol cepat (**Catat Biaya**, **Catat Panen**, **Foto Hama**), serta kartu ajakan **"Mulai catat biaya kebun Anda"** saat siklus aktif belum punya transaksi.
- **Bedengan**: Opsi hitung biaya dari stok bibit & tombol **"Ambil dari Keuangan"**; perbandingan antar bedengan dan **Bedengan Terbaik beserta alasannya** tampil saat minimal 2 bedengan punya data panen.
- **Catat Panen**: Input berat (kg), tanggal, harga jual/kg (otomatis hitung pemasukan), nama pembeli, dan jenis penjualan (mentah/keripik/pakan).
- **Jadwal & Notifikasi**: Menambahkan penyiangan 3–4 minggu & 2 bulan, pupuk susulan bulan 1 & 2, pengendalian babi hutan, serta notifikasi lokal offline **H-1 & Hari H** dengan opsi nonaktifkan.

### Fase 6 — Hama, Label Manual & Persiapan Model TFLite
- **Label Manual (Tanpa Klaim AI Palsu)**: Menghapus tampilan "Label AI" & keyakinan AI dari UI, PDF, dan Excel selama `AppConfig.aiModelEnabled = false`; migrasi aman v6 membersihkan label AI otomatis lama dan mempertahankan label pilihan petani.
- **Dataset Foto**: Kategori wajib **Tanaman Sehat**, target per kelas dapat diubah (default **100 foto/kelas**), kartu panduan foto 30 cm yang dapat ditutup, metadata lengkap (bagian tanaman, umur HST, cuaca, umur gejala), dan tombol **"Hubungi PPL"** (WhatsApp/Telepon).
- **Gejala & Pelatihan**: Penambahan gejala kutu putih & tungau, ekspor Manifest JSON v2 (path relatif), skrip Python `tools/train_tflite.py`, dan panduan `docs/TRAINING.md`.

### Fase 7 — Sinkronisasi Cloud Supabase Aman & Offline-First
- Migrasi aman **SQLite v6** melengkapi `id`, `updated_at`, `deleted_at`, dan `sync_status` pada seluruh 12 tabel sinkron.
- Antrean sinkronisasi dengan cek internet, retry jeda bertahap (exponential backoff), resolusi konflik **`updated_at` terbaru menang** per baris + log konflik lokal, kompresi foto + kontrol data seluler/Wi-Fi, serta skrip SQL lengkap dengan **Row Level Security (RLS)** di `docs/supabase_schema.sql`.

### Fase 8 — Pengujian & Perilisan `v1.5.0`
- Unit test menyeluruh mencakup kalkulator, simulasi bisnis, jadwal, diagnosa, PDF/Excel, backup-restore `.zip`, resolusi konflik, dan kompatibilitas data v1.4.0 → v1.5.0.
- Checklist pengujian manual lengkap di `docs/TEST_CHECKLIST.md`.
