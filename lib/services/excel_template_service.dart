import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'zip_backup_service.dart';

enum ImportDataType {
  inventaris,
  bibit,
  transaksi,
  bedengan,
  panen,
  jadwal,
  petak,
  hargaPembeli,
  kelompokTani,
  hama,
  kalkulator,
  simulasiOlahan,
}

class TemplateTypeSpec {
  final ImportDataType type;
  final String title;
  final String subtitle;
  final String fileName;
  final String dbTable;
  final bool supportsPhotoZip;
  final bool isSimulationBatch;
  final List<String> headers;
  final List<List<String>> exampleRows;
  final Map<String, List<String>> dropdownsByColLetter;
  final List<String> instructions;

  const TemplateTypeSpec({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.fileName,
    required this.dbTable,
    this.supportsPhotoZip = false,
    this.isSimulationBatch = false,
    required this.headers,
    required this.exampleRows,
    required this.dropdownsByColLetter,
    required this.instructions,
  });
}

/// Pembuat file template Excel (.xlsx) 3-sheet (`Petunjuk`, `Data`, `Pilihan`)
/// untuk seluruh 12 jenis data/simulasi UbiTrack, lengkap dengan dropdown validasi Excel,
/// paket unduh semua template (.zip), serta dukungan impor paket ZIP (Excel + foto).
class ExcelTemplateService {
  ExcelTemplateService._();

  static const List<String> inventoryConditions = ['Baik', 'Cukup', 'Rusak'];
  static const List<String> seedConditions = [
    'Sangat Baik',
    'Baik',
    'Kurang Baik',
  ];
  static const List<String> txTypes = ['Biaya', 'Pemasukan'];
  static const List<String> txCategories = [
    'Bibit',
    'Pupuk',
    'Tenaga Kerja',
    'Transportasi',
    'Olah Lahan',
    'Pestisida / Perawatan',
    'Panen',
    'Penjualan Panen',
    'Lainnya',
  ];
  static const List<String> bedFertilizers = [
    'Pupuk Kompos / Kandang',
    'Pupuk Kimia (NPK / Urea / KCl)',
    'Campuran Kompos + Kimia',
    'Tanpa Pupuk (Kontrol)',
  ];
  static const List<String> harvestChannels = [
    'Mentah',
    'Keripik',
    'Pakan',
    'Gaplek',
  ];
  static const List<String> taskCategories = [
    'persiapan',
    'tanam',
    'pupuk',
    'rawat',
    'hama',
    'panen',
  ];
  static const List<String> taskStatuses = ['pending', 'done', 'cancelled'];
  static const List<String> buyerProductTypes = [
    'Umbi Mentah',
    'Gaplek',
    'Keripik',
    'Pakan / Silase',
  ];
  static const List<String> pestManualLabels = [
    'tungau_merah',
    'kutu_putih',
    'hawar_bakteri',
    'busuk_akar',
    'virus_mosaik',
    'babi_tikus',
    'sehat',
    'belum_pasti',
  ];
  static const List<String> plantParts = [
    'Daun',
    'Batang',
    'Akar/Umbi',
    'Kebun',
  ];
  static const List<String> weathers = [
    'Cerah',
    'Mendung',
    'Hujan',
    'Kemarau Panas',
  ];
  static const List<String> harvestScenarios = [
    'Konservatif',
    'Normal',
    'Optimis',
  ];

  static TemplateTypeSpec specFor(ImportDataType type) {
    switch (type) {
      case ImportDataType.inventaris:
        return const TemplateTypeSpec(
          type: ImportDataType.inventaris,
          title: 'Inventaris Barang',
          subtitle: 'Alat kebun (cangkul, sprayer, karung) + opsional foto ZIP.',
          fileName: 'Template_UbiTrack_Inventaris.xlsx',
          dbTable: 'inventory_items',
          supportsPhotoZip: true,
          headers: [
            'nama',
            'harga_satuan',
            'jumlah',
            'kondisi',
            'catatan',
            'nama_file_foto',
            'keterangan_foto',
          ],
          exampleRows: [
            [
              'CONTOH - Cangkul Baja',
              '85000',
              '2',
              'Baik',
              'CONTOH - Baris ini tidak ikut diimpor',
              'cangkul1.jpg',
              'Cangkul baru',
            ],
            [
              'CONTOH - Sprayer 16L',
              '250000',
              '1',
              'Cukup',
              'CONTOH - Bisa impor .xlsx saja atau .zip + foto',
              'sprayer1.jpg; sprayer2.jpg',
              'Tampak depan; Nosel',
            ],
          ],
          dropdownsByColLetter: {'D': inventoryConditions},
          instructions: [
            'Isi data di sheet "Data" mulai dari baris ke-4 (di bawah 2 baris CONTOH).',
            'Baris bertanda "CONTOH" otomatis dilewati saat impor.',
            'Kolom nama, harga_satuan, dan jumlah WAJIB diisi. Angka tidak boleh negatif.',
            'Kolom kondisi gunakan pilihan: Baik, Cukup, atau Rusak.',
            'Kolom nama_file_foto & keterangan_foto OPSIONAL: pisahkan banyak foto dengan tanda titik koma (;).',
            'Jika menyertakan foto, satukan file Excel ini + foto-fotonya ke dalam 1 file .zip lalu impor file .zip tersebut.',
          ],
        );

      case ImportDataType.bibit:
        return const TemplateTypeSpec(
          type: ImportDataType.bibit,
          title: 'Stok Bibit',
          subtitle: 'Daftar stok stek bibit singkong beserta asal dan harga.',
          fileName: 'Template_UbiTrack_Bibit.xlsx',
          dbTable: 'seed_stocks',
          headers: ['jenis', 'jumlah', 'harga', 'asal_bibit', 'kondisi'],
          exampleRows: [
            ['CONTOH - Singkong Manis / Lokal', '500', '1000', 'Kebun Sendiri', 'Sangat Baik'],
            ['CONTOH - Singkong Gajah', '300', '1200', 'Kelompok Tani', 'Baik'],
          ],
          dropdownsByColLetter: {'E': seedConditions},
          instructions: [
            'Isi data di sheet "Data" mulai baris ke-4.',
            'Kolom jenis, jumlah (stek), dan harga (per stek) WAJIB diisi.',
            'Angka jumlah dan harga tidak boleh negatif.',
            'Kolom kondisi gunakan pilihan: Sangat Baik, Baik, atau Kurang Baik.',
            'Baris bertanda CONTOH otomatis tidak diimpor.',
          ],
        );

      case ImportDataType.transaksi:
        return const TemplateTypeSpec(
          type: ImportDataType.transaksi,
          title: 'Transaksi Keuangan',
          subtitle: 'Catatan biaya kebun & pemasukan (mendukung multi-lahan + foto nota ZIP).',
          fileName: 'Template_UbiTrack_Transaksi.xlsx',
          dbTable: 'transactions',
          supportsPhotoZip: true,
          headers: [
            'tanggal',
            'jenis',
            'kategori',
            'keterangan',
            'jumlah_rupiah',
            'nama_petak_atau_siklus',
            'nama_file_foto',
            'keterangan_foto',
          ],
          exampleRows: [
            [
              '15/01/2026',
              'Biaya',
              'Pupuk',
              'CONTOH - Beli Urea 2 karung',
              '240000',
              'Kebun Utama',
              'nota_pupuk.jpg',
              'Nota toko tani',
            ],
            [
              '20/10/2026',
              'Pemasukan',
              'Penjualan Panen',
              'CONTOH - Jual umbi segar',
              '1500000',
              '',
              '',
              '',
            ],
          ],
          dropdownsByColLetter: {
            'B': txTypes,
            'C': txCategories,
          },
          instructions: [
            'Format tanggal WAJIB DD/MM/YYYY (contoh: 15/01/2026).',
            'Kolom jenis pilih: Biaya atau Pemasukan. Kolom kategori pilih dari sheet "Pilihan".',
            'Kolom jumlah_rupiah wajib angka positif (boleh Rp 240.000 atau 240000).',
            'Kolom nama_petak_atau_siklus OPSIONAL: isi jika ingin membagi data ke beberapa lahan sekaligus; kosongkan untuk lahan aktif.',
            'Untuk melampirkan foto nota, isi nama_file_foto lalu kemas Excel + foto ke dalam 1 file .zip.',
          ],
        );

      case ImportDataType.bedengan:
        return const TemplateTypeSpec(
          type: ImportDataType.bedengan,
          title: 'Bedengan & Hasil Panen',
          subtitle: 'Bedengan uji coba lengkap: tanggal tanam, detail pupuk, biaya, hasil panen & foto ZIP.',
          fileName: 'Template_UbiTrack_Bedengan.xlsx',
          dbTable: 'beds',
          supportsPhotoZip: true,
          headers: [
            'nama',
            'jumlah_pokok',
            'varietas',
            'jenis_pupuk',
            'biaya',
            'tanggal_tanam',
            'detail_pupuk',
            'panen_kg',
            'harga_jual_per_kg',
            'catatan',
            'nama_petak_atau_siklus',
            'nama_file_foto',
            'keterangan_foto',
          ],
          exampleRows: [
            [
              'CONTOH - Bedengan 1',
              '100',
              'Singkong Manis / Lokal',
              'Pupuk Kompos / Kandang',
              '150000',
              '01/02/2026',
              'Kompos 2 karung + dolomit 10 kg',
              '380',
              '2000',
              'Umbi besar & rata',
              'Kebun Utama',
              'bed1_awal.jpg; bed1_panen.jpg',
              'Umur 1 bln; Hasil panen',
            ],
            [
              'CONTOH - Bedengan 2',
              '100',
              'Singkong Gajah',
              'Tanpa Pupuk (Kontrol)',
              '50000',
              '01/02/2026',
              'Kontrol tanpa pupuk',
              '0',
              '1800',
              'Belum panen',
              '',
              '',
              '',
            ],
          ],
          dropdownsByColLetter: {'D': bedFertilizers},
          instructions: [
            'Kolom WAJIB: nama dan jumlah_pokok (> 0). Kolom lainnya boleh dikosongkan bila belum ada.',
            'Kolom tanggal_tanam pakai format DD/MM/YYYY (bila kosong otomatis hari ini).',
            'Kolom panen_kg isi 0 atau kosong jika bedengan belum dipanen; isi angka kg jika sudah panen.',
            'Kolom nama_petak_atau_siklus OPSIONAL untuk memasukkan bedengan ke lahan/siklus tertentu.',
            'Kolom nama_file_foto & keterangan_foto mendukung banyak foto (pisahkan dengan titik koma ;) lewat file .zip.',
          ],
        );

      case ImportDataType.panen:
        return const TemplateTypeSpec(
          type: ImportDataType.panen,
          title: 'Panen',
          subtitle: 'Catatan berat panen (kg), harga jual/kg, pembeli, jenis jual & foto ZIP.',
          fileName: 'Template_UbiTrack_Panen.xlsx',
          dbTable: 'transactions',
          supportsPhotoZip: true,
          headers: [
            'tanggal',
            'bedengan_atau_petak',
            'berat_kg',
            'harga_per_kg',
            'pembeli',
            'jenis_penjualan',
            'nama_petak_atau_siklus',
            'nama_file_foto',
            'keterangan_foto',
          ],
          exampleRows: [
            [
              '10/11/2026',
              'CONTOH - Kebun Utama',
              '500',
              '2000',
              'Pak Budi',
              'Mentah',
              'Kebun Utama',
              'panen1.jpg',
              'Timbang di kebun',
            ],
            [
              '18/11/2026',
              'CONTOH - Bedengan 1',
              '120',
              '2500',
              'Bu Sari',
              'Keripik',
              '',
              '',
              '',
            ],
          ],
          dropdownsByColLetter: {'F': harvestChannels},
          instructions: [
            'Format tanggal WAJIB DD/MM/YYYY (contoh: 10/11/2026).',
            'Kolom berat_kg dan harga_per_kg WAJIB diisi angka positif.',
            'Kolom jenis_penjualan pilih: Mentah, Keripik, Pakan, atau Gaplek.',
            'Total pemasukan (berat_kg x harga_per_kg) otomatis masuk ke Keuangan & Beranda.',
            'Isi nama_petak_atau_siklus bila mengimpor panen dari beberapa lahan berbeda.',
          ],
        );

      case ImportDataType.jadwal:
        return const TemplateTypeSpec(
          type: ImportDataType.jadwal,
          title: 'Jadwal Kegiatan',
          subtitle: 'Daftar jadwal olah lahan, tanam, pemupukan, penyiangan & panen.',
          fileName: 'Template_UbiTrack_Jadwal.xlsx',
          dbTable: 'schedule_tasks',
          headers: [
            'tanggal',
            'kegiatan',
            'kategori',
            'catatan',
            'status',
            'nama_petak_atau_siklus',
          ],
          exampleRows: [
            [
              '10/01/2026',
              'CONTOH - Tebar Dolomit & Olah Guludan',
              'persiapan',
              'Dosis 150 kg/ha sesuai pH',
              'done',
              'Kebun Utama',
            ],
            [
              '15/02/2026',
              'CONTOH - Pupuk Susulan 1 (Urea + KCl)',
              'pupuk',
              'Jarak 10 cm dari pangkal batang',
              'pending',
              '',
            ],
          ],
          dropdownsByColLetter: {
            'C': taskCategories,
            'E': taskStatuses,
          },
          instructions: [
            'Kolom WAJIB: tanggal (DD/MM/YYYY) dan kegiatan.',
            'Kolom kategori pilih: persiapan, tanam, pupuk, rawat, hama, atau panen.',
            'Kolom status pilih: pending (belum), done (selesai), atau cancelled (batal). Default: pending.',
            'Jadwal yang diimpor otomatis ikut menghitung Diagram Donut & Tracker 7 Tahap Progres!',
          ],
        );

      case ImportDataType.petak:
        return const TemplateTypeSpec(
          type: ImportDataType.petak,
          title: 'Petak & Siklus Tanam (Multi-Lahan)',
          subtitle: 'Tambah banyak lahan & musim tanam sekaligus (otomatis buat jadwal standar).',
          fileName: 'Template_UbiTrack_Petak_Siklus.xlsx',
          dbTable: 'plots',
          headers: [
            'nama_petak',
            'luas_ha',
            'jenis_tanah',
            'ph_tanah',
            'nama_siklus',
            'varietas',
            'jarak_baris_cm',
            'jarak_tanam_cm',
            'tanggal_tanam',
          ],
          exampleRows: [
            [
              'CONTOH - Lahan Bukit Utara',
              '0,5',
              'Ultisol Merah Kuning',
              '5,2',
              'MT 1 2026',
              'Singkong Manis / Lokal',
              '100',
              '80',
              '01/02/2026',
            ],
            [
              'CONTOH - Lahan Pinggir Sungai',
              '0,75',
              'Aluvial',
              '5,8',
              'MT 1 2026',
              'Singkong Gajah',
              '100',
              '100',
              '15/02/2026',
            ],
          ],
          dropdownsByColLetter: {},
          instructions: [
            'Cocok jika Anda mengelola beberapa lahan berbeda sekaligus!',
            'Kolom WAJIB: nama_petak, luas_ha (> 0), nama_siklus, dan tanggal_tanam (DD/MM/YYYY).',
            'Angka desimal boleh memakai koma (0,5) atau titik (0.5).',
            'Jika nama_petak sama dengan petak yang sudah ada, aplikasi otomatis menambahkan siklus baru pada petak tersebut.',
            'Setiap siklus baru otomatis dibuatkan jadwal budidaya lengkap dari tanggal tanam.',
          ],
        );

      case ImportDataType.hargaPembeli:
        return const TemplateTypeSpec(
          type: ImportDataType.hargaPembeli,
          title: 'Harga Pembeli / Tengkulak',
          subtitle: 'Daftar perbandingan harga beli umbi, gaplek, keripik & nomor WA pembeli.',
          fileName: 'Template_UbiTrack_Harga_Pembeli.xlsx',
          dbTable: 'buyer_prices',
          headers: [
            'nama_pembeli',
            'jenis_produk',
            'harga_per_kg',
            'lokasi',
            'no_wa',
            'tanggal',
            'catatan',
          ],
          exampleRows: [
            [
              'CONTOH - Pak Hendra (Tengkulak)',
              'Umbi Mentah',
              '2100',
              'Pasar Barong Tongkok',
              '081234567890',
              '12/06/2026',
              'Ambil langsung di kebun',
            ],
            [
              'CONTOH - Koperasi Tani Makmur',
              'Keripik',
              '28000',
              'Melak',
              '085211223344',
              '15/06/2026',
              'Minimal 20 kg kemasan rapi',
            ],
          ],
          dropdownsByColLetter: {'B': buyerProductTypes},
          instructions: [
            'Kolom WAJIB: nama_pembeli dan harga_per_kg (> 0).',
            'Kolom jenis_produk pilih: Umbi Mentah, Gaplek, Keripik, atau Pakan / Silase.',
            'Kolom tanggal format DD/MM/YYYY (bila kosong otomatis hari ini).',
          ],
        );

      case ImportDataType.kelompokTani:
        return const TemplateTypeSpec(
          type: ImportDataType.kelompokTani,
          title: 'Anggota Kelompok Tani',
          subtitle: 'Daftar anggota kelompok tani, luas lahan, varietas & perkiraan panen.',
          fileName: 'Template_UbiTrack_Kelompok_Tani.xlsx',
          dbTable: 'group_members',
          headers: [
            'nama_anggota',
            'luas_ha',
            'varietas',
            'tanggal_tanam',
            'perkiraan_panen_ton',
            'no_wa',
            'catatan',
          ],
          exampleRows: [
            [
              'CONTOH - Pak Suryadi',
              '0,5',
              'Singkong Manis / Lokal',
              '01/02/2026',
              '7,5',
              '081345678901',
              'Lahan dekat balai kampung',
            ],
            [
              'CONTOH - Bu Rahmawati',
              '1,0',
              'Singkong Gajah',
              '15/02/2026',
              '16',
              '082198765432',
              'Siap panen bersama',
            ],
          ],
          dropdownsByColLetter: {},
          instructions: [
            'Kolom WAJIB: nama_anggota, luas_ha (> 0), dan tanggal_tanam (DD/MM/YYYY).',
            'Kolom perkiraan_panen_ton boleh dikosongkan (otomatis 0 bila kosong).',
            'Berguna untuk menggabungkan rencana panen seluruh anggota kelompok tani.',
          ],
        );

      case ImportDataType.hama:
        return const TemplateTypeSpec(
          type: ImportDataType.hama,
          title: 'Pengamatan Hama & Dataset Foto',
          subtitle: 'Impor data hama/dummy + banyak foto & keterangan lewat 1 file .zip!',
          fileName: 'Template_UbiTrack_Hama_Dataset.xlsx',
          dbTable: 'pest_logs',
          supportsPhotoZip: true,
          headers: [
            'tanggal',
            'nama_petak_atau_siklus',
            'dugaan_hama',
            'label_manual',
            'bagian_tanaman',
            'umur_hst',
            'cuaca',
            'umur_gejala_hari',
            'tindakan',
            'catatan',
            'nama_file_foto',
            'keterangan_foto',
          ],
          exampleRows: [
            [
              '10/04/2026',
              'Kebun Utama',
              'CONTOH - Tungau Merah',
              'tungau_merah',
              'Daun',
              '65',
              'Kemarau Panas',
              '3',
              'Semprot air sabun di bawah daun',
              'Serangan ringan di pinggir bedengan',
              'tungau_atas.jpg; tungau_bawah.jpg',
              'Daun atas berbintik; Bawah daun ada jaring',
            ],
            [
              '12/04/2026',
              '',
              'CONTOH - Tanaman Sehat',
              'sehat',
              'Daun',
              '67',
              'Cerah',
              '0',
              'Tidak perlu tindakan',
              'Sampel sehat untuk dataset',
              'sehat_01.jpg',
              'Daun hijau segar',
            ],
          ],
          dropdownsByColLetter: {
            'D': pestManualLabels,
            'E': plantParts,
            'G': weathers,
          },
          instructions: [
            'Mendukung 2 cara impor: (1) File Excel .xlsx/.csv saja (untuk simulasi/data dummy), ATAU (2) 1 file .zip berisi Excel ini + file foto (.jpg/.png)!',
            'Kolom WAJIB: tanggal (DD/MM/YYYY) dan dugaan_hama.',
            'Kolom label_manual pilih dari sheet "Pilihan" (tungau_merah, kutu_putih, hawar_bakteri, busuk_akar, virus_mosaik, babi_tikus, sehat, belum_pasti).',
            'Untuk banyak foto dalam 1 baris: pisahkan nama file dengan titik koma (;), contoh: foto1.jpg; foto2.jpg.',
            'Keterangan masing-masing foto juga dipisahkan dengan titik koma (;), contoh: Daun atas; Daun bawah.',
            'Semua foto yang berhasil dicocokkan di dalam .zip otomatis masuk ke Dataset Foto dan ikut tampil di Laporan PDF!',
          ],
        );

      case ImportDataType.kalkulator:
        return const TemplateTypeSpec(
          type: ImportDataType.kalkulator,
          title: 'Kalkulator Bibit, Pupuk & HOK (Multi-Skenario)',
          subtitle: 'Simulasikan banyak skenario luas/jarak/pH/dosis sekaligus dari Excel!',
          fileName: 'Template_UbiTrack_Kalkulator.xlsx',
          dbTable: '',
          isSimulationBatch: true,
          headers: [
            'nama_skenario',
            'luas_ha',
            'jarak_baris_cm',
            'jarak_tanam_cm',
            'ph_tanah',
            'urea_kg_ha',
            'sp36_kg_ha',
            'kcl_kg_ha',
            'kandang_min_ton_ha',
            'kandang_max_ton_ha',
            'skenario_panen',
          ],
          exampleRows: [
            [
              'CONTOH - Lahan 0,5 ha Standar',
              '0,5',
              '100',
              '80',
              '5,0',
              '200',
              '100',
              '150',
              '10',
              '20',
              'Konservatif',
            ],
            [
              'CONTOH - Lahan 1 ha Rapat',
              '1,0',
              '80',
              '80',
              '5,5',
              '220',
              '120',
              '160',
              '12',
              '20',
              'Normal',
            ],
          ],
          dropdownsByColLetter: {'K': harvestScenarios},
          instructions: [
            'Isi sebanyak mungkin skenario lahan di sheet "Data" mulai baris ke-4.',
            'Kolom WAJIB: nama_skenario dan luas_ha (> 0). Kolom lainnya bila kosong memakai standar UbiTrack.',
            'Kolom skenario_panen pilih: Konservatif (10-15 t/ha), Normal (15-20 t/ha), atau Optimis (20-25 t/ha).',
            'Saat diimpor, UbiTrack menghitung seluruh skenario otomatis dalam tabel perbandingan & hasilnya bisa diekspor kembali ke Excel!',
          ],
        );

      case ImportDataType.simulasiOlahan:
        return const TemplateTypeSpec(
          type: ImportDataType.simulasiOlahan,
          title: 'Simulasi Olahan Bisnis (Multi-Skenario)',
          subtitle: 'Bandingkan banyak skenario Jual Mentah vs Keripik vs Pakan/Silase dari Excel!',
          fileName: 'Template_UbiTrack_Simulasi_Olahan.xlsx',
          dbTable: '',
          isSimulationBatch: true,
          headers: [
            'nama_skenario',
            'panen_segar_kg',
            'harga_mentah_kg',
            'rendemen_keripik_persen',
            'harga_keripik_kg',
            'upah_keripik_kg',
            'minyak_kg',
            'kemasan_kg',
            'bahan_bakar_kg',
            'biaya_pirt',
            'risiko_tak_laku_persen',
            'hari_kerja_sendiri',
            'upah_harian',
            'rendemen_pakan_persen',
            'nilai_pakan_kg',
            'biaya_pakan_kg',
          ],
          exampleRows: [
            [
              'CONTOH - Uji Skala Kecil 50 kg',
              '50',
              '1800',
              '32',
              '28000',
              '1200',
              '1500',
              '700',
              '500',
              '0',
              '10',
              '1',
              '100000',
              '85',
              '2600',
              '450',
            ],
            [
              'CONTOH - Produksi 1.000 kg + PIRT',
              '1000',
              '2000',
              '30',
              '30000',
              '1200',
              '1500',
              '700',
              '500',
              '150000',
              '10',
              '8',
              '100000',
              '85',
              '2600',
              '450',
            ],
          ],
          dropdownsByColLetter: {},
          instructions: [
            'Isi sebanyak mungkin skenario olahan di sheet "Data" mulai baris ke-4.',
            'Kolom WAJIB: nama_skenario dan panen_segar_kg (> 0). Kolom biaya/rendemen yang dikosongkan memakai nilai standar.',
            'Saat diimpor, UbiTrack menampilkan perbandingan lengkap Laba Bersih & Laba/Jam seluruh skenario sekaligus!',
          ],
        );
    }
  }

  /// Menghasilkan file `.xlsx` 3-sheet (`Petunjuk`, `Data`, `Pilihan`) lengkap dengan dropdown.
  static Uint8List generateTemplateXlsx(ImportDataType type) {
    final spec = specFor(type);

    final petunjukRows = <List<Object>>[
      ['PETUNJUK PENGISIAN TEMPLATE UBITRACK - ${spec.title.toUpperCase()}'],
      ['No', 'Aturan Pengisian'],
      ...spec.instructions.asMap().entries.map((e) => [e.key + 1, e.value]),
      ['', ''],
      ['Format Tanggal', 'DD/MM/YYYY (contoh: 25/08/2026)'],
      ['Format Angka', 'Angka murni (150000) atau format Indonesia (Rp 150.000 / 0,5)'],
      ['Baris Contoh', '2 baris awal di sheet Data bertanda CONTOH tidak ikut diimpor.'],
      if (spec.supportsPhotoZip)
        [
          'Impor ZIP + Foto',
          'Satukan file Excel ini + file foto (.jpg/.png) ke dalam 1 file .zip. Pisahkan banyak nama foto dengan titik koma (;).',
        ],
    ];

    final dataRows = <List<Object>>[
      spec.headers,
      ...spec.exampleRows,
    ];

    final dropdownEntries = spec.dropdownsByColLetter.entries.toList();
    final maxOptions = dropdownEntries.fold<int>(
      0,
      (m, e) => e.value.length > m ? e.value.length : m,
    );
    final pilihanRows = <List<Object>>[];
    if (dropdownEntries.isEmpty) {
      pilihanRows.add(['Keterangan']);
      pilihanRows.add(['Tidak ada pilihan dropdown khusus untuk jenis data ini.']);
    } else {
      pilihanRows.add(
        dropdownEntries.map((e) => 'Pilihan Kolom ${e.key}').toList(),
      );
      for (var r = 0; r < maxOptions; r++) {
        pilihanRows.add(
          dropdownEntries
              .map((e) => r < e.value.length ? e.value[r] : '')
              .toList(),
        );
      }
    }

    final dvBuf = StringBuffer();
    if (dropdownEntries.isNotEmpty) {
      dvBuf.write('<dataValidations count="${dropdownEntries.length}">');
      for (var i = 0; i < dropdownEntries.length; i++) {
        final targetCol = dropdownEntries[i].key;
        final optCount = dropdownEntries[i].value.length;
        final pilihanCol = _colLetter(i);
        final lastRow = optCount + 1;
        dvBuf.write(
          '<dataValidation type="list" allowBlank="1" showInputMessage="1" '
          'showErrorMessage="1" sqref="${targetCol}2:${targetCol}500">'
          '<formula1>Pilihan!\$$pilihanCol\$2:\$$pilihanCol\$$lastRow</formula1>'
          '</dataValidation>',
        );
      }
      dvBuf.write('</dataValidations>');
    }

    return _buildMultiSheetXlsx([
      _TemplateSheetXml(name: 'Petunjuk', rows: petunjukRows),
      _TemplateSheetXml(
        name: 'Data',
        rows: dataRows,
        extraTrailingXml: dvBuf.toString(),
      ),
      _TemplateSheetXml(name: 'Pilihan', rows: pilihanRows),
    ]);
  }

  /// Menghasilkan 1 file `.zip` berisi SELURUH 12 template `.xlsx` + panduan singkat.
  static Uint8List generateAllTemplatesZip() {
    final entries = <String, Uint8List>{};
    final guideLines = <String>[
      'PAKET LENGKAP TEMPLATE EXCEL UBITRACK (12 TEMPLATE)',
      '===================================================',
      'Cara pakai:',
      '1. Pilih file template sesuai kebutuhan lalu isi pada sheet "Data" mulai baris ke-4.',
      '2. Biarkan atau hapus 2 baris CONTOH (baris bertanda CONTOH otomatis dilewati).',
      '3. Impor melalui menu "Lainnya > Template dan Impor Data" atau tombol Excel di pojok atas layar terkait.',
      '4. Untuk mengimpor data beserta banyak foto sekaligus (Hama/Dataset, Bedengan, Inventaris, Transaksi, Panen):',
      '   - Isi kolom nama_file_foto (pisahkan banyak foto dengan tanda ; misalnya: foto1.jpg; foto2.jpg)',
      '   - Isi kolom keterangan_foto (opsional, pisahkan dengan tanda ;)',
      '   - Kemas file Excel + semua file foto ke dalam 1 file .zip, lalu impor file .zip tersebut.',
      '',
      'Daftar Template:',
    ];
    for (final t in ImportDataType.values) {
      final spec = specFor(t);
      entries[spec.fileName] = generateTemplateXlsx(t);
      guideLines.add('- ${spec.fileName} : ${spec.title}');
    }
    entries['CARA_PAKAI_TEMPLATE.txt'] =
        Uint8List.fromList(utf8.encode(guideLines.join('\r\n')));
    return ZipBackupService.encodeZipStored(entries);
  }

  /// Membuat file Excel sederhana berisi daftar baris bermasalah beserta alasan errornya.
  static Uint8List generateErrorReportXlsx({
    required String title,
    required List<String> headers,
    required List<({int rowNumber, List<String> rawValues, String reason})>
        errors,
  }) {
    final rows = <List<Object>>[
      ['Baris_Ke', 'Alasan_Error', ...headers],
      ...errors.map(
        (e) => [
          e.rowNumber,
          e.reason,
          ...List.generate(
            headers.length,
            (i) => i < e.rawValues.length ? e.rawValues[i] : '',
          ),
        ],
      ),
    ];
    return _buildMultiSheetXlsx([
      _TemplateSheetXml(name: 'Daftar_Error', rows: rows),
    ]);
  }

  /// Mengekspor tabel hasil simulasi multi-skenario (Kalkulator / Simulasi Olahan) ke Excel `.xlsx`.
  static Uint8List generateBatchResultXlsx({
    required String sheetName,
    required List<String> headers,
    required List<List<Object>> dataRows,
  }) {
    return _buildMultiSheetXlsx([
      _TemplateSheetXml(
        name: sheetName,
        rows: [headers, ...dataRows],
      ),
    ]);
  }

  static Uint8List _buildMultiSheetXlsx(List<_TemplateSheetXml> sheets) {
    final entries = <String, Uint8List>{};

    final ctBuf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
      ..write(
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      ..write('<Default Extension="xml" ContentType="application/xml"/>')
      ..write(
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
      ..write(
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');

    final wbSheets = StringBuffer();
    final wbRels = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
      ..write(
          '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>');

    for (var i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      final s = sheets[i];
      ctBuf.write(
        '<Override PartName="/xl/worksheets/sheet$idx.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
      wbSheets.write(
        '<sheet name="${_xmlEsc(s.name)}" sheetId="$idx" r:id="rId$idx"/>',
      );
      wbRels.write(
        '<Relationship Id="rId$idx" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$idx.xml"/>',
      );
      entries['xl/worksheets/sheet$idx.xml'] =
          Uint8List.fromList(utf8.encode(_buildSheetXml(s)));
    }

    ctBuf.write('</Types>');
    wbRels.write('</Relationships>');

    entries['[Content_Types].xml'] =
        Uint8List.fromList(utf8.encode(ctBuf.toString()));
    entries['_rels/.rels'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
      ),
    );
    entries['xl/workbook.xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets>$wbSheets</sheets>'
        '</workbook>',
      ),
    );
    entries['xl/_rels/workbook.xml.rels'] =
        Uint8List.fromList(utf8.encode(wbRels.toString()));
    entries['xl/styles.xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<fonts count="2">'
        '<font><sz val="11"/><name val="Calibri"/></font>'
        '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
        '</fonts>'
        '<fills count="3">'
        '<fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FF2E7D32"/></patternFill></fill>'
        '</fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="2">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
        '</cellXfs>'
        '</styleSheet>',
      ),
    );

    return ZipBackupService.encodeZipStored(entries);
  }

  static String _buildSheetXml(_TemplateSheetXml sheet) {
    final maxCols = sheet.rows.fold<int>(
      0,
      (m, r) => r.length > m ? r.length : m,
    );
    final colWidths = List<int>.filled(maxCols, 14);
    for (final r in sheet.rows) {
      for (var c = 0; c < r.length; c++) {
        final len = r[c].toString().length + 4;
        if (len > colWidths[c]) colWidths[c] = len.clamp(12, 48);
      }
    }

    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');

    if (maxCols > 0) {
      buf.write('<cols>');
      for (var c = 0; c < maxCols; c++) {
        buf.write(
          '<col min="${c + 1}" max="${c + 1}" width="${colWidths[c]}" customWidth="1"/>',
        );
      }
      buf.write('</cols>');
    }

    buf.write('<sheetData>');
    for (var rIdx = 0; rIdx < sheet.rows.length; rIdx++) {
      final rowNum = rIdx + 1;
      final row = sheet.rows[rIdx];
      buf.write('<row r="$rowNum">');
      for (var cIdx = 0; cIdx < row.length; cIdx++) {
        final ref = '${_colLetter(cIdx)}$rowNum';
        final val = row[cIdx];
        final styleAttr = rIdx == 0 ? ' s="1"' : '';
        if (val is num) {
          buf.write('<c r="$ref"$styleAttr><v>$val</v></c>');
        } else {
          buf.write(
            '<c r="$ref"$styleAttr t="inlineStr"><is><t>${_xmlEsc(val.toString())}</t></is></c>',
          );
        }
      }
      buf.write('</row>');
    }
    buf.write('</sheetData>');
    if (sheet.extraTrailingXml.isNotEmpty) {
      buf.write(sheet.extraTrailingXml);
    }
    buf.write('</worksheet>');
    return buf.toString();
  }

  static String _colLetter(int index) {
    var n = index;
    var result = '';
    while (n >= 0) {
      result = String.fromCharCode((n % 26) + 65) + result;
      n = (n ~/ 26) - 1;
    }
    return result;
  }

  static String _xmlEsc(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}

class _TemplateSheetXml {
  final String name;
  final List<List<Object>> rows;
  final String extraTrailingXml;

  const _TemplateSheetXml({
    required this.name,
    required this.rows,
    this.extraTrailingXml = '',
  });
}
