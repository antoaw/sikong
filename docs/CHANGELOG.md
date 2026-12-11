# Catatan Perubahan SiKong (CHANGELOG)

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
