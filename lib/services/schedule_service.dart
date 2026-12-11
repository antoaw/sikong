import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'calculator_service.dart';

class ScheduleService {
  ScheduleService._();
  static const _uuid = Uuid();

  static int makeNotificationId(String taskId) {
    var hash = 0;
    for (final unit in taskId.codeUnits) {
      hash = ((hash * 31) + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1001 : hash;
  }

  static List<ScheduleTask> generateForCycle({
    required PlantingCycle cycle,
    required double areaHa,
  }) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final calc = CalculatorService.calculate(
      areaHa: areaHa,
      spacingRowCm: cycle.spacingRowCm,
      spacingColCm: cycle.spacingColCm,
    );

    final base = DateTime(
      cycle.plantingDate.year,
      cycle.plantingDate.month,
      cycle.plantingDate.day,
    );

    final specs = <({
      int offsetDays,
      String title,
      String category,
      String notes,
    })>[
      (
        offsetDays: -14,
        title: 'Olah lahan, buat guludan & tebar dolomit + pupuk kandang',
        category: 'persiapan',
        notes:
            'Bersihkan lahan, olah tanah 20–30 cm, buat guludan. Tebar dolomit '
            '${calc.dolomiteMinKg.round()}–${calc.dolomiteMaxKg.round()} kg '
            'dan pupuk kandang ${calc.manureMinTon.toStringAsFixed(1)}–'
            '${calc.manureMaxTon.toStringAsFixed(1)} ton.',
      ),
      (
        offsetDays: 0,
        title: 'Penanaman stek & pupuk dasar SP-36',
        category: 'tanam',
        notes:
            'Tanam ±${calc.baseCuttings} stek sehat (panjang 20–25 cm, 5–7 mata tunas) '
            'dengan jarak ${cycle.spacingRowCm}x${cycle.spacingColCm} cm + SP-36 '
            '${calc.sp36Kg.round()} kg.',
      ),
      (
        offsetDays: 14,
        title: 'Cek tunas awal & patroli hama (2 minggu)',
        category: 'hama',
        notes:
            'Periksa stek yang belum bertunas serta tanda gangguan tikus/babi hutan atau kutu putih.',
      ),
      (
        offsetDays: 24,
        title: 'Penyiangan gulma ke-1 & penyulaman (3-4 minggu)',
        category: 'rawat',
        notes:
            'Bersihkan gulma di sekitar tanaman muda (umur 3-4 minggu) dan sulam stek yang mati memakai cadangan 5-10%.',
      ),
      (
        offsetDays: 30,
        title: 'Pemupukan susulan 1 (Umur 1 bulan)',
        category: 'pupuk',
        notes:
            'Berikan setengah dosis Urea (${calc.ureaStage1Kg.round()} kg) dan '
            'setengah dosis KCl (${calc.kclStage1Kg.round()} kg) di sisi tanaman.',
      ),
      (
        offsetDays: 45,
        title: 'Cek hama & penyakit berkala (1,5 bulan)',
        category: 'hama',
        notes:
            'Amati bagian bawah daun untuk gejala tungau merah, kutu putih, atau bercak hawar bakteri.',
      ),
      (
        offsetDays: 60,
        title: 'Penyiangan gulma ke-2, pembumbunan & pupuk susulan 2 (2 bulan)',
        category: 'pupuk',
        notes:
            'Bersihkan gulma umur 2 bulan, tinggikan guludan, dan berikan sisa setengah dosis Urea (${calc.ureaStage2Kg.round()} kg) dan KCl (${calc.kclStage2Kg.round()} kg).',
      ),
      (
        offsetDays: 90,
        title: 'Cek pertumbuhan & pengendalian babi hutan awal (3 bulan)',
        category: 'hama',
        notes:
            'Periksa keliling kebun, bersihkan semak pinggir lahan, dan siapkan pagar/penghalau babi hutan.',
      ),
      (
        offsetDays: 120,
        title: 'Pengendalian babi hutan, cek pagar & drainase (4 bulan)',
        category: 'hama',
        notes:
            'Umbi mulai membesar - perkuat pagar keliling/bunyi-bunyian untuk mencegah babi hutan & pastikan guludan tidak tergenang air.',
      ),
      (
        offsetDays: 150,
        title: 'Patroli babi hutan & tikus (5 bulan)',
        category: 'hama',
        notes:
            'Rutin cek jejak babi hutan dan tikus di pinggir kebun terutama setelah hujan.',
      ),
      (
        offsetDays: 180,
        title: 'Monitoring kesehatan tanaman (6 bulan)',
        category: 'hama',
        notes:
            'Catat dan foto tanaman bermasalah di menu Hama untuk evaluasi kebun dan diskusi PPL.',
      ),
      (
        offsetDays: 240,
        title: 'Cek kematangan umbi / mulai panen (8 bulan)',
        category: 'panen',
        notes:
            'Cabut 2–3 rumpun sampel untuk cek ukuran & rasa umbi. Estimasi hasil '
            '${calc.estimatedHarvestMinTon.toStringAsFixed(1)}–'
            '${calc.estimatedHarvestMaxTon.toStringAsFixed(1)} ton.',
      ),
      (
        offsetDays: 300,
        title: 'Target panen utama selesai (10 bulan)',
        category: 'panen',
        notes:
            'Catat total berat panen dan penjualan di menu Keuangan, lalu bagikan laporan ke kelompok tani.',
      ),
    ];

    return specs.map((spec) {
      final id = _uuid.v4();
      return ScheduleTask(
        id: id,
        cycleId: cycle.id,
        title: spec.title,
        category: spec.category,
        dueDate: base.add(Duration(days: spec.offsetDays)),
        notes: spec.notes,
        isDone: false,
        notifyEnabled: true,
        notificationId: makeNotificationId(id),
        updatedAt: nowIso,
      );
    }).toList();
  }
}
