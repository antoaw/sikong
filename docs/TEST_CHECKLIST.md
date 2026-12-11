# Checklist Pengujian Manual SiKong v1.5.0 (`docs/TEST_CHECKLIST.md`)

Gunakan daftar uji ini di HP Android setelah memasang `SiKong-v1.5.0-release.apk` untuk memastikan seluruh alur kerja kebun berjalan lancar secara offline maupun saat sinkronisasi.

---

## 1. Tambah & Edit Petak serta Siklus Tanam
- [ ] **Langkah**: Buka **Beranda > Kelola Petak > Tambah Petak**. Coba kosongkan luas atau isi `-1` lalu tekan **Simpan**.
  - **Hasil diharapkan**: Muncul pesan error merah berbahasa Indonesia (`"Luas lahan wajib diisi dan harus lebih dari 0 ha."`), data tidak tersimpan.
- [ ] **Langkah**: Isi petak valid (mis. `Petak Baru`, `0.5` ha, pH `5.0`) lalu buat siklus tanam baru.
  - **Hasil diharapkan**: Varietas default tersimpan bersih sebagai `Singkong Manis / Lokal` (tanpa `(cek PPL)`), jadwal otomatis langsung terbentuk.
- [ ] **Langkah**: Ketuk ikon **Edit** dan **Hapus** pada siklus tanam.
  - **Hasil diharapkan**: Form edit berjalan normal (tidak ada teks/dropdown terpotong), hapus meminta konfirmasi dulu.

## 2. Bedengan, Peringatan Stok Bibit & Perbandingan
- [ ] **Langkah**: Pastikan stok bibit di menu **Aset & Bibit > Jenis Bibit** mis. `150` stek. Buka **Bedengan > Tambah Bedengan**, isi `200` pokok.
  - **Hasil diharapkan**: Muncul kotak peringatan kuning: *"Stok bibit 150, kebutuhan bedengan 200. Kurang 50 stek."* namun tombol **Tambah** tetap bisa disimpan (tidak memblokir).
- [ ] **Langkah**: Unggah 2–3 foto perkembangan bedengan dengan keterangan (mis. `Baru tanam`, `Umur 3 bln`). Ketuk foto pada kartu bedengan.
  - **Hasil diharapkan**: Foto terbuka **layar penuh**, dapat dicubit/zoom dan digeser kiri-kanan.
- [ ] **Langkah**: Isi panen pada 1 bedengan saja lalu buka tab **Perbandingan Hasil**. Setelah itu isi panen pada bedengan ke-2.
  - **Hasil diharapkan**: Saat baru 1 bedengan panen muncul info perlu minimal 2 bedengan; setelah 2 bedengan panen muncul kartu **Bedengan Terbaik** beserta alasannya dan grafik perbandingan.

## 3. Catat Biaya, Catat Panen & Jadwal
- [ ] **Langkah**: Dari Beranda, ketuk tombol cepat **Catat Biaya** lalu catat biaya pupuk dengan foto nota.
  - **Hasil diharapkan**: Biaya masuk ke Keuangan, foto nota tampil sebagai thumbnail dan dapat diperbesar full-screen.
- [ ] **Langkah**: Ketuk **Catat Panen**, isi berat `1000` kg, harga/kg `1.800`, nama pembeli `Pak Budi`, jenis `Jual Mentah`.
  - **Hasil diharapkan**: Total pemasukan otomatis terhitung `Rp 1.800.000` dan langsung masuk ke ringkasan Beranda & Keuangan.
- [ ] **Langkah**: Di tab **Jadwal**, centang kegiatan yang tanggal rencananya masih di masa depan.
  - **Hasil diharapkan**: Muncul dialog konfirmasi `"Kegiatan ini dijadwalkan tanggal [tgl]. Tetap tandai selesai?"`. Bila dikonfirmasi, tanggal **Realisasi selesai** tampil terpisah dari tanggal **Rencana**.

## 4. Backup & Restore `.ZIP` (Termasuk Foto)
- [ ] **Langkah**: Buka **Profil > Cadangkan Data**.
  - **Hasil diharapkan**: Terbentuk file `SiKong_Backup_YYYYMMDD.zip`, Share Sheet Android terbuka (bisa dikirim ke WhatsApp/Google Drive), dan status cadangan di Beranda terbarui.
- [ ] **Langkah**: Uji **Hapus Data Uji** (konfirmasi ganda ketik `HAPUS`). Pastikan profil & akun tetap ada.
  - **Hasil diharapkan**: Transaksi, inventaris, bibit, bedengan, hama, aktivitas terhapus; nama petani & login tetap utuh.
- [ ] **Langkah**: Buka **Profil > Pulihkan Data**, pilih file `.zip` tadi, cek ringkasan jumlah data & foto, lalu pilih **Timpa**.
  - **Hasil diharapkan**: Semua data kebun dan seluruh foto kembali tampil utuh seperti semula.

## 5. Ekspor PDF & Excel
- [ ] **Langkah**: Buka **Profil > Ekspor Laporan Lengkap ke PDF**. Uji opsi **Sertakan foto = Ya (Hemat)** dan **Tidak**.
  - **Hasil diharapkan**: File bernama `SiKong_Laporan_YYYYMMDD_HHmm.pdf`, tidak ada karakter kotak (`□`), tabel Riwayat Aktivitas tidak terpotong, ada bagian Estimasi vs Realisasi Panen, Status Bedengan, Rekap Biaya, footer tanggal + versi + nomor halaman, dan maksimal 6 foto per halaman.
- [ ] **Langkah**: Buka **Profil > Ekspor Laporan Lengkap ke Excel (.xlsx)** dan buka file di WPS/Google Sheets/Excel.
  - **Hasil diharapkan**: Terdapat 7 sheet terpisah (`Ringkasan`, `Keuangan`, `Inventaris`, `Bibit`, `Bedengan`, `Aktivitas`, `Hama`) dengan header tebal hijau, format Rupiah, dan lebar kolom rapi.

## 6. Mode Pesawat (100% Offline)
- [ ] **Langkah**: Aktifkan **Mode Pesawat** di HP (matikan Wi-Fi & data seluler).
- [ ] **Langkah**: Buka aplikasi, tambah transaksi, foto bedengan, buka Kalkulator & Simulasi Bisnis, cek Panduan, buat PDF & Backup `.zip`.
  - **Hasil diharapkan**: Seluruh fitur berjalan normal tanpa macet atau error jaringan.

## 7. Hama, Kontak PPL & Sinkronisasi Supabase
- [ ] **Langkah**: Simpan nomor PPL di **Profil > Kontak PPL**. Buka **Hama & Penyakit**, centang gejala tungau/kutu putih, pastikan tidak ada tulisan "Label AI / keyakinan AI", tekan **Hubungi PPL**.
  - **Hasil diharapkan**: Membuka opsi WhatsApp/Telepon ke nomor PPL; form foto menampilkan panduan 30 cm (bisa ditutup) dan metadata lengkap.
- [ ] **Langkah**: Nyalakan internet, isi URL & Anon Key proyek Supabase (yang sudah menjalankan `docs/supabase_schema.sql`), tekan **Sinkronkan Sekarang**.
  - **Hasil diharapkan**: Data pending tersinkron ke Supabase, jumlah menunggu berkurang menjadi `0`, waktu **Terakhir tersinkron** terbarui.
