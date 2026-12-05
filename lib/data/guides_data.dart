class GuideSection {
  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final List<String> points;
  final String caution;

  const GuideSection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.points,
    this.caution = '',
  });
}

const List<GuideSection> kBudidayaGuides = [
  GuideSection(
    id: 'tanah_persiapan',
    title: '1. Pengolahan Lahan & Tanah Masam (Dugaan Ultisol)',
    subtitle: 'Persiapan lahan bekas gusuran / tanah kekuningan-kemerahan',
    badge: 'Persiapan',
    points: [
      'Cek pH tanah terlebih dahulu (tanah kekuningan/kemerahan umumnya masam di kisaran pH 4,5–5,5).',
      'Bersihkan sisa tunggul, semak, dan gulma secara tuntas.',
      'Olah tanah sedalam 20–30 cm agar gembur dan perakaran umbi berkembang maksimal.',
      'Buat guludan (bedengan) agar air hujan tidak menggenang dan mencegah busuk akar.',
      'Tebar kapur dolomit (500–1.000 kg per 0,5 ha) dan pupuk kandang matang (5–10 ton per 0,5 ha) sekitar 1–2 minggu sebelum tanam.',
    ],
    caution:
        'Dosis dolomit adalah acuan umum—pastikan pH aktual bersama PPL setempat.',
  ),
  GuideSection(
    id: 'bibit_stek',
    title: '2. Pemilihan Bibit Stek & Jarak Tanam',
    subtitle: 'Kunci hasil panen tinggi dan bebas penyakit mosaik',
    badge: 'Bibit',
    points: [
      'Ambil stek dari tanaman induk yang sehat, bebas gejala mosaik/kutu putih, berumur 8–12 bulan.',
      'Gunakan bagian batang tengah yang sudah berkayu (bukan pucuk muda dan bukan pangkal terlalu tua).',
      'Potong stek sepanjang 20–25 cm dengan 5–7 mata tunas aktif; potong rata/miring rapi agar tidak pecah.',
      'Jarak tanam anjuran: 100 x 80 cm (sekitar 6.250 stek untuk 0,5 ha).',
      'Siapkan cadangan bibit 5–10% (315–625 stek per 0,5 ha) untuk penyulaman di umur 2–3 minggu.',
    ],
  ),
  GuideSection(
    id: 'varietas',
    title: '3. Pemilihan Varietas Sesuai Tujuan Panen',
    subtitle: 'Keripik, jual mentah, atau pakan ternak',
    badge: 'Varietas',
    points: [
      'Untuk Keripik / Konsumsi Langsung: pilih varietas manis berkadar sianida (HCN) rendah, daging renyah/empuk (contoh: Mentega, Manggu, Adira 1, Malang 1, atau varietas manis lokal).',
      'Untuk Jual Mentah / Pati Tinggi: pilih varietas berpotensi hasil tinggi dan kadar pati bagus (contoh: UJ-5 / Kasesart, Malang 4, Malang 6, atau klon unggul yang diterima tengkulak lokal).',
      'Jika lahan dipakai untuk tiga tujuan (pakan, keripik, jual mentah), pertimbangkan membagi menjadi 2 petak berbeda sesuai karakter varietas.',
      'Selalu cek ketersediaan bibit lokal dan selera pembeli/tengkulak di sekitar Kutai Barat sebelum membeli stek dalam jumlah besar.',
    ],
  ),
  GuideSection(
    id: 'pemupukan',
    title: '4. Panduan Pemupukan Berimbang (Acuan 0,5 Ha)',
    subtitle: 'Waktu dan pembagian dosis agar pupuk tidak terbuang',
    badge: 'Pupuk',
    points: [
      'Sebelum / Saat Tanam: Dolomit (500–1.000 kg), Pupuk Kandang matang (5–10 ton), dan SP-36 (50 kg).',
      'Umur 1 Bulan (Susulan 1): Setengah dosis Urea (50 kg) + setengah dosis KCl (37,5 kg).',
      'Umur 3 Bulan (Susulan 2): Sisa setengah dosis Urea (50 kg) + sisa setengah dosis KCl (37,5 kg).',
      'Berikan pupuk di lubang/parit dangkal berjarak 10–15 cm dari pangkal batang lalu tutup tanah tipis agar tidak hanyut hujan.',
      'Gunakan menu Kalkulator untuk menyesuaikan otomatis jika luas petak bukan 0,5 ha.',
    ],
    caution:
        'Konfirmasi dosis akhir dan ketersediaan pupuk subsidi dengan penyuluh (PPL).',
  ),
  GuideSection(
    id: 'perawatan_panen',
    title: '5. Perawatan Rutin & Panen (8–10 Bulan)',
    subtitle: 'Penyiangan, pengendalian hama, dan estimasi hasil',
    badge: 'Panen',
    points: [
      'Lakukan penyiangan gulma pertama di umur 3 minggu dan kedua di umur 2 bulan disertai pembumbunan guludan.',
      'Lakukan patroli hama setiap 2 minggu: cek tungau merah di bawah daun, kutu putih di pucuk, bercak hawar bakteri, dan pagar untuk babi hutan/tikus.',
      'Singkong umumnya siap panen di umur 8–10 bulan (cek sampel 2–3 rumpun lebih dulu).',
      'Perkiraan hasil panen: 15–25 ton/ha (sekitar 7,5–12,5 ton untuk lahan 0,5 ha) bila perawatan optimal.',
    ],
  ),
  GuideSection(
    id: 'pakan_hcn',
    title: '6. Keamanan Pakan Ternak (Mengurangi Kadar HCN)',
    subtitle: 'Wajib diolah sebelum diberikan ke ternak agar aman',
    badge: 'Pakan Ternak',
    points: [
      'Umbi dan daun singkong mengandung senyawa sianida (HCN) yang berisiko meracuni ternak jika diberikan mentah dalam jumlah besar, terutama varietas pahit.',
      'Cara 1 — Rajang & Jemur (Gaplek): kupas/cuci umbi, iris tipis, lalu jemur di bawah terik matahari sampai kering (kadar HCN turun drastis).',
      'Cara 2 — Fermentasi (Silase): cacah umbi/kulit/daun singkong, campur dedak/molases/EM4, simpan rapat kedap udara (anaerob) selama 14–21 hari.',
      'Cara 3 — Perebusan / Pengukusan: efektif menurunkan HCN untuk skala pemberian pakan langsung.',
      'Untuk daun singkong sebagai hijauan, layukan dulu minimal 1 hari di tempat teduh atau buat silase sebelum diberikan ke kambing/sapi.',
    ],
    caution:
        'Jangan memberikan singkong mentah segar (terutama varietas pahit atau kulit umbi mentah) langsung dalam jumlah banyak ke ternak.',
  ),
];
