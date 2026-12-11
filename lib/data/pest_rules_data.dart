class SymptomOption {
  final String id;
  final String label;
  final String part; // Daun | Batang | Akar/Umbi | Kebun

  const SymptomOption({
    required this.id,
    required this.label,
    required this.part,
  });
}

class PestRule {
  final String id;
  final String name;
  final String category; // Hama | Penyakit
  final String aiLabel;
  final List<String> symptomIds;
  final String summary;
  final List<String> actions;
  final String prevention;

  const PestRule({
    required this.id,
    required this.name,
    required this.category,
    required this.aiLabel,
    required this.symptomIds,
    required this.summary,
    required this.actions,
    required this.prevention,
  });
}

const List<SymptomOption> kSymptomOptions = [
  SymptomOption(
    id: 'daun_bercak_kuning_kecil',
    label: 'Daun bercak kuning halus menyebar, daun tampak kusam/kering',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'jaring_halus_bawah_daun',
    label: 'Ada jaring halus / bintik merah kecil di bawah daun (ciri tungau)',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'lapisan_putih_kapas',
    label: 'Ada serangga kutu putih seperti kapas di pucuk, daun, atau batang muda',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'embun_jelaga_semut',
    label: 'Daun lengket/berembun jelaga hitam & banyak semut di pucuk (kutu putih)',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'pucuk_keriting_kerdil',
    label: 'Pucuk daun keriting, menggulung, atau pertumbuhan kerdil',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'bercak_basah_bersudut',
    label: 'Bercak basah bersudut di daun lalu mengering seperti terbakar',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'lendir_batang_layu',
    label: 'Batang mengeluarkan lendir kekuningan & pucuk layu mati',
    part: 'Batang',
  ),
  SymptomOption(
    id: 'belang_hijau_kuning_mosaik',
    label: 'Daun belang hijau-kuning (mosaik) dan bentuk daun melintir',
    part: 'Daun',
  ),
  SymptomOption(
    id: 'layu_mendadak_tanah_lembab',
    label: 'Tanaman layu mendadak padahal tanah lembab / tergenang',
    part: 'Akar/Umbi',
  ),
  SymptomOption(
    id: 'umbi_busuk_bau',
    label: 'Akar/umbi lunak, kehitaman, busuk, dan berbau tidak sedap',
    part: 'Akar/Umbi',
  ),
  SymptomOption(
    id: 'guludan_terbongkar',
    label: 'Guludan tanah terbongkar / umbi dimakan dengan bekas gigitan',
    part: 'Kebun',
  ),
  SymptomOption(
    id: 'batang_patah_jejak',
    label: 'Banyak batang patah di pinggir kebun disertai jejak kaki/lubang',
    part: 'Kebun',
  ),
];

const List<PestRule> kPestRules = [
  PestRule(
    id: 'tungau_merah',
    name: 'Tungau Merah (Red Spider Mite)',
    category: 'Hama',
    aiLabel: 'tungau_merah',
    symptomIds: [
      'daun_bercak_kuning_kecil',
      'jaring_halus_bawah_daun',
      'pucuk_keriting_kerdil',
    ],
    summary:
        'Sering menyerang saat musim kemarau/panas. Menghisap cairan daun sehingga daun menguning dan rontok.',
    actions: [
      'Pangkas dan jauhkan daun yang terserang berat.',
      'Semprot bagian bawah daun dengan air sabun lembut atau pestisida nabati (ekstrak mimba/bawang putih).',
      'Bila serangan luas, konsultasikan penggunaan akarisida dengan PPL setempat.',
    ],
    prevention:
        'Gunakan stek sehat, jaga kelembaban kebun, dan periksa bawah daun tiap 2 minggu saat kemarau.',
  ),
  PestRule(
    id: 'kutu_putih',
    name: 'Kutu Putih (Mealybug)',
    category: 'Hama',
    aiLabel: 'kutu_putih',
    symptomIds: [
      'lapisan_putih_kapas',
      'embun_jelaga_semut',
      'pucuk_keriting_kerdil',
    ],
    summary:
        'Koloni kutu berwarna putih seperti kapas menempel di pucuk dan batang muda, menghambat pertumbuhan.',
    actions: [
      'Potong pucuk yang terserang berat dan musnahkan (jangan dibuang di sekitar kebun).',
      'Semprot larutan air sabun/minyak nabati langsung ke koloni kutu.',
      'Jaga musuh alami seperti kepik pemangsa kutu.',
    ],
    prevention:
        'Jangan mengambil bibit stek dari tanaman yang pernah terserang kutu putih.',
  ),
  PestRule(
    id: 'hawar_bakteri',
    name: 'Hawar Bakteri (Cassava Bacterial Blight)',
    category: 'Penyakit',
    aiLabel: 'hawar_bakteri',
    symptomIds: [
      'bercak_basah_bersudut',
      'lendir_batang_layu',
    ],
    summary:
        'Penyakit bakteri yang menyebar cepat saat hujan dan angin, dapat mematikan pucuk hingga batang.',
    actions: [
      'Cabut atau pangkas bagian tanaman yang terinfeksi berat dan bakar/kubur jauh dari kebun.',
      'Bersihkan parang/alat potong setelah memotong tanaman sakit agar tidak menular.',
      'Hindari masuk kebun saat daun sedang sangat basah.',
    ],
    prevention:
        'Pilih bibit stek dari kebun sehat, atur jarak tanam tidak terlalu rapat, dan lakukan rotasi tanaman.',
  ),
  PestRule(
    id: 'busuk_akar',
    name: 'Busuk Akar / Busuk Umbi',
    category: 'Penyakit',
    aiLabel: 'busuk_akar',
    symptomIds: [
      'layu_mendadak_tanah_lembab',
      'umbi_busuk_bau',
    ],
    summary:
        'Disebabkan jamur tanah pada lahan yang terlalu lembab, tergenang air, atau drainase buruk.',
    actions: [
      'Perbaiki saluran drainase dan tinggikan guludan segera agar air hujan cepat mengalir.',
      'Cabut tanaman yang umbinya busuk agar jamur tidak menyebar ke rumpun tetangga.',
      'Tambahkan kapur dolomit dan bahan organik matang pada lahan yang masam/padat.',
    ],
    prevention:
        'Selalu tanam di atas guludan (bukan tanah rata yang mudah tergenang) dan cek pH tanah.',
  ),
  PestRule(
    id: 'virus_mosaik',
    name: 'Penyakit Virus Mosaik',
    category: 'Penyakit',
    aiLabel: 'virus_mosaik',
    symptomIds: [
      'belang_hijau_kuning_mosaik',
      'pucuk_keriting_kerdil',
    ],
    summary:
        'Penyakit virus yang menular lewat bibit stek terinfeksi dan serangga kutu kebul. Tidak bisa disembuhkan dengan obat.',
    actions: [
      'Cabut dan musnahkan tanaman yang bergejala berat sejak dini agar tidak jadi sumber penularan.',
      'Kendalikan serangga penular (kutu kebul) di sekitar kebun.',
      'Tandai rumpun yang sehat khusus untuk calon bibit musim berikutnya.',
    ],
    prevention:
        'Kunci utama adalah bibit stek bebas gejala dari tanaman sehat berumur 8–12 bulan.',
  ),
  PestRule(
    id: 'babi_tikus',
    name: 'Hama Babi Hutan & Tikus',
    category: 'Hama',
    aiLabel: 'babi_tikus',
    symptomIds: [
      'guludan_terbongkar',
      'batang_patah_jejak',
    ],
    summary:
        'Serangan mamalia pengganggu terutama saat umbi mulai membesar (umur 4 bulan ke atas) atau dekat semak/hutan.',
    actions: [
      'Bersihkan semak di pinggir kebun agar tidak jadi sarang tikus dan jalur babi hutan.',
      'Pasang pagar keliling (kawat/kayu/jaring) atau alat bunyi/lampu jaga di titik masuk.',
      'Koordinasikan ronda/pengendalian bersama kelompok tani bila serangan masif.',
    ],
    prevention:
        'Sanitasi keliling kebun sejak awal tanam dan perkuat pagar sebelum tanaman berumur 4 bulan.',
  ),
];
