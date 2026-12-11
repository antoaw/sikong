# Peta Proyek SiKong (Project Map)

Dokumen ini memetakan seluruh arsitektur teknis aplikasi **SiKong** pada posisi baseline **v1.4.0+5** (100% offline-first Android untuk petani singkong di Dilang Puti, Kutai Barat).

---

## 1. Stack & Versi

| Komponen | Teknologi / Paket | Versi |
|---|---|---|
| Framework UI | Flutter (Material 3) | CI Flutter `3.50.2` (Dart SDK `>=3.4.0 <4.0.0`) |
| Versi Aplikasi Baseline | `pubspec.yaml` | `1.4.0+5` |
| Database Lokal | `sqflite` (`sikong_v1.db`) | `^2.4.1` (Schema SQLite `v5`) |
| State Management | `ChangeNotifier` (`AppState`) + `AnimatedBuilder` | Bawaan Flutter |
| Notifikasi Lokal | `flutter_local_notifications` + `timezone` | `^19.0.0` / `^0.10.0` |
| Kamera & Galeri | `image_picker` + `cross_file` | `^1.1.2` / `^0.3.4` |
| Kompresi & Olah Gambar | `image` | `>=4.5.0 <4.11.0` |
| Ekspor PDF | `pdf` | `^3.11.1` |
| Ekspor Excel (`.xlsx`) | Writer OOXML + PKZIP Stored murni Dart (`export_service.dart`) | Internal (0 dependensi luar) |
| Berbagi & WhatsApp | `share_plus` + `url_launcher` | `^11.0.0` / `^6.3.1` |
| Keamanan & Hashing | `crypto` (SHA-256) | `^3.0.3` |
| Sinkronisasi Cloud (opsional) | `http` (REST PostgREST Supabase) | `^1.2.0` |
| Utilitas | `uuid` (`^4.5.1`), `intl` (`^0.20.2`), `path` (`^1.9.0`), `path_provider` (`^2.1.5`) | — |
| CI/CD | GitHub Actions (`ubuntu-latest`, Java 21, Flutter stable) | `.github/workflows/build-apk.yml` |

---

## 2. Struktur Folder

```text
sikong/
├── .github/workflows/build-apk.yml   # Pipeline analyze, test, build release APK & GitHub Releases
├── assets/icon/sikong_icon.png       # Ikon resmi aplikasi
├── docs/
│   └── PROJECT_MAP.md                # Dokumen peta proyek ini
├── scripts/configure_android.py      # Patch AndroidManifest, desugaring, mipmap launcher icons
├── supabase/schema.sql               # Skema tabel cloud Supabase
├── test/domain_services_test.dart    # Unit test layanan domain, model, PDF/Excel
├── pubspec.yaml                      # Deklarasi versi & dependensi
└── lib/
    ├── main.dart                     # Entry point, tema, inisialisasi AppState & gerbang Login
    ├── data/
    │   ├── database_helper.dart      # SQLite helper (sikong_v1.db v5), migrasi v1→v5, CRUD, backup/restore JSON
    │   ├── guides_data.dart          # Panduan offline budidaya, varietas, & penurunan HCN
    │   └── pest_rules_data.dart      # Daftar gejala & aturan diagnosa hama/penyakit
    ├── models/
    │   └── models.dart               # Semua model domain (PhotoAttachment, FarmerProfile, Plot, PlantingCycle, PlantingBed, ScheduleTask, FarmTransaction, PestLog, InventoryItem, SeedStock, BuyerPrice, GroupMember, ActivityLogEntry)
    ├── state/
    │   └── app_state.dart            # State management terpusat (ChangeNotifier)
    ├── services/
    │   ├── backup_service.dart       # Simpan foto permanen, snapshot JSON, share file & WhatsApp
    │   ├── bed_analysis_service.dart # Analisis & perbandingan antar bedengan/varietas/pupuk
    │   ├── business_calculator_service.dart # Simulasi olahan (Mentah vs Keripik vs Pakan/Silase)
    │   ├── calculator_service.dart   # Kalkulator kebutuhan bibit stek, pupuk, dolomit, estimasi panen
    │   ├── cloud_sync_service.dart   # Push data pending ke Supabase PostgREST
    │   ├── diagnosis_service.dart    # Mesin pencocokan gejala hama/penyakit berbasis aturan
    │   ├── export_service.dart       # Generator PDF (siklus & lengkap + grafik + foto) & Excel (.xlsx)
    │   ├── notification_service.dart # Penjadwalan notifikasi lokal Android (tanpa internet)
    │   ├── report_service.dart       # Ringkasan untung-rugi, format Rupiah, ekspor CSV
    │   └── schedule_service.dart     # Generator jadwal otomatis H-14 sampai H+300
    ├── utils/
    │   └── rupiah_input_formatter.dart # Pemformat angka ribuan bertitik otomatis pada input Rupiah
    ├── widgets/
    │   └── photo_gallery_widgets.dart  # PhotoViewerScreen (full-screen zoom), PhotoThumbnailStrip, MultiPhotoEditorField
    └── screens/                      # 18 halaman UI aplikasi
```

---

## 3. Skema Database Lokal (`sikong_v1.db`, SQLite v5)

Dikelola pada `lib/data/database_helper.dart`. Seluruh tabel sinkron menggunakan `id TEXT PRIMARY KEY` (UUID), `updated_at`, `deleted_at` (soft delete), dan `sync_status` (`pending` / `synced`).

| No | Tabel | Kolom Utama |
|---|---|---|
| 1 | `farmers` | `id`, `name`, `farmer_group`, `village`, `timezone`, `photo_path`, `total_land_ha`, `username`, `password_hash`, `require_login`, `updated_at`, `sync_status` |
| 2 | `plots` | `id`, `farmer_id`, `name`, `area_ha`, `soil_type`, `soil_ph`, `location_note`, `updated_at`, `deleted_at`, `sync_status` |
| 3 | `planting_cycles` | `id`, `plot_id`, `name`, `variety`, `spacing_row_cm`, `spacing_col_cm`, `planting_date`, `target_usage`, `status`, `updated_at`, `deleted_at`, `sync_status` |
| 4 | `beds` | `id`, `cycle_id`, `bed_name`, `plant_count`, `seed_variety`, `fertilizer_type`, `fertilizer_detail`, `treatment_cost_idr`, `planted_date`, `harvested_plants`, `harvest_kg`, `harvest_price_per_kg`, `quality_note`, `photo_path`, `photos_json`, `note`, `updated_at`, `deleted_at`, `sync_status` |
| 5 | `schedule_tasks` | `id`, `cycle_id`, `title`, `category`, `due_date`, `notes`, `is_done`, `notify_enabled`, `notification_id`, `updated_at`, `deleted_at`, `sync_status` |
| 6 | `transactions` | `id`, `cycle_id`, `type`, `category`, `amount_idr`, `weight_kg`, `sales_channel`, `tx_date`, `note`, `photos_json`, `updated_at`, `deleted_at`, `sync_status` |
| 7 | `pest_logs` | `id`, `cycle_id`, `observed_at`, `symptom_ids`, `suspected_pest`, `match_score`, `photo_path`, `photos_json`, `ai_label`, `action_taken`, `note`, `updated_at`, `deleted_at`, `sync_status` |
| 8 | `inventory_items` | `id`, `name`, `price_idr`, `quantity`, `condition`, `note`, `photo_path`, `photos_json`, `updated_at`, `deleted_at`, `sync_status` |
| 9 | `seed_stocks` | `id`, `seed_type`, `quantity`, `origin`, `price_idr`, `condition`, `updated_at`, `deleted_at`, `sync_status` |
| 10 | `buyer_prices` | `id`, `buyer_name`, `product_type`, `price_per_kg`, `location`, `whatsapp_phone`, `recorded_at`, `note`, `updated_at`, `deleted_at`, `sync_status` |
| 11 | `group_members` | `id`, `member_name`, `area_ha`, `variety`, `planting_date`, `estimated_harvest_ton`, `whatsapp_phone`, `note`, `updated_at`, `deleted_at`, `sync_status` |
| 12 | `activity_logs` | `id`, `timestamp`, `category`, `action`, `title`, `detail`, `updated_at`, `deleted_at`, `sync_status` |
| 13 | `app_settings` | `key TEXT PRIMARY KEY`, `value TEXT` (menyimpan konfigurasi lokal seperti URL/Key Supabase, waktu sinkron terakhir) |

**Riwayat Migrasi Aman:** `v1` (inti kebun/jadwal/keuangan/hama) → `v2` (inventaris, stok bibit, akun profil) → `v3` (harga pembeli, kelompok tani, `app_settings`) → `v4` (bedengan uji coba, riwayat aktivitas) → `v5` (kolom `photos_json` pada `transactions`, `pest_logs`, `inventory_items`, `beds`).

---

## 4. Daftar Layar (`lib/screens/`)

| File Layar | Peran / Fungsi |
|---|---|
| `home_shell.dart` | Navigasi bawah 5 tab: Beranda, Jadwal, Keuangan, Aset & Bibit, Profil |
| `login_screen.dart` | Gerbang login lokal (username + password SHA-256) bila diaktifkan |
| `dashboard_screen.dart` | Beranda: header petani, pemilih petak/siklus aktif, tombol aksi cepat, ringkasan keuangan & jadwal terdekat |
| `plots_screen.dart` | CRUD petak kebun & CRUD siklus tanam (termasuk edit, hapus, ubah status, buat ulang jadwal) |
| `beds_screen.dart` | CRUD bedengan uji perlakuan + multi-foto + tab perbandingan hasil & rekomendasi |
| `schedule_screen.dart` | Daftar jadwal tanam, filter, centang selesai, pengingat notifikasi, CRUD jadwal |
| `finance_screen.dart` | Ringkasan untung-rugi, grafik biaya/siklus, CRUD biaya & panen (+ multi-foto), bagikan PDF ke WhatsApp, ekspor CSV |
| `assets_hub_screen.dart` | Container tab untuk Inventaris Barang & Jenis Bibit |
| `inventory_screen.dart` | Tabel CRUD inventaris barang + multi-foto + total harga inventaris |
| `seeds_screen.dart` | CRUD stok jenis bibit + total nilai bibit |
| `calculator_screen.dart` | Kalkulator kebutuhan bibit stek, pupuk (Urea/SP-36/KCl/dolomit/kompos), dan estimasi panen |
| `business_screen.dart` | Tab Simulasi Olahan (Mentah vs Keripik vs Pakan) & Tab Harga Pembeli/Tengkulak (+ chat WhatsApp) |
| `pest_screen.dart` | Tab Diagnosa Gejala berbasis aturan + Tab Riwayat & Progres Dataset Foto AI + ekspor manifest JSON |
| `group_dashboard_screen.dart` | Dasbor gabungan anggota kelompok tani (total luas, estimasi panen, kontak WhatsApp) |
| `activity_log_screen.dart` | Riwayat aktivitas otomatis & jurnal manual petani |
| `guide_screen.dart` | Panduan offline budidaya singkong, varietas, dan pengolahan HCN |
| `profile_screen.dart` | Data diri, foto profil, akun login, ekspor Laporan Lengkap PDF/Excel, Sinkronisasi Supabase, Backup/Restore JSON, izin notifikasi |

---

## 5. Lokasi Modul Kunci

| Modul | Lokasi Kode |
|---|---|
| **State Management** | `lib/state/app_state.dart` (`AppState` extends `ChangeNotifier`) |
| **Kalkulator Bibit & Pupuk** | Logika: `lib/services/calculator_service.dart` • UI: `lib/screens/calculator_screen.dart` |
| **Simulasi Bisnis / Olahan** | Logika: `lib/services/business_calculator_service.dart` • UI: `lib/screens/business_screen.dart` |
| **Ekspor PDF** | `lib/services/export_service.dart` (`generateCycleFinancePdf`, `generateFullReportPdf`) • Dipanggil dari `finance_screen.dart` & `profile_screen.dart` |
| **Ekspor Excel (`.xlsx`)** | `lib/services/export_service.dart` (`generateFullReportExcel`, `_buildXlsxBytes`) • Dipanggil dari `profile_screen.dart` |
| **Hama & Dataset AI** | Aturan: `lib/data/pest_rules_data.dart` • Diagnosa: `lib/services/diagnosis_service.dart` • UI & Manifest JSON: `lib/screens/pest_screen.dart` • Simpan foto lokal: `lib/services/backup_service.dart` |
| **Penampil & Galeri Multi-Foto** | `lib/widgets/photo_gallery_widgets.dart` (`PhotoViewerScreen`, `PhotoThumbnailStrip`, `MultiPhotoEditorField`) |
| **Sinkronisasi Supabase** | `lib/services/cloud_sync_service.dart` • Skema SQL: `supabase/schema.sql` |
