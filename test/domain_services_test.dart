import 'package:flutter_test/flutter_test.dart';
import 'package:sikong/models/models.dart';
import 'package:sikong/services/calculator_service.dart';
import 'package:sikong/services/diagnosis_service.dart';
import 'package:sikong/services/report_service.dart';
import 'package:sikong/services/schedule_service.dart';

void main() {
  group('CalculatorService', () {
    test('menghitung stek dan pupuk akurat untuk 0,5 ha jarak 100x80 cm pH 5.0',
        () {
      final result = CalculatorService.calculate(
        areaHa: 0.5,
        spacingRowCm: 100,
        spacingColCm: 80,
        soilPh: 5.0,
      );

      expect(result.baseCuttings, 6250);
      expect(result.ureaKg, 100.0);
      expect(result.sp36Kg, 50.0);
      expect(result.kclKg, 75.0);
      expect(result.dolomiteMinKg, 500.0);
      expect(result.dolomiteMaxKg, 1000.0);
      expect(result.manureMinTon, 5.0);
      expect(result.manureMaxTon, 10.0);
      expect(result.estimatedHarvestMinTon, 7.5);
      expect(result.estimatedHarvestMaxTon, 12.5);
    });

    test('menyesuaikan dolomit lebih rendah jika pH > 6.0', () {
      final result = CalculatorService.calculate(
        areaHa: 0.5,
        soilPh: 6.5,
      );
      expect(result.dolomiteMinKg, 0.0);
      expect(result.dolomiteMaxKg, 150.0);
    });
  });

  group('ScheduleService', () {
    test('membuat jadwal lengkap dari H-14 sampai H+300', () {
      final cycle = PlantingCycle(
        id: 'cycle-1',
        plotId: 'plot-1',
        name: 'MT 1 2026',
        variety: 'Lokal',
        plantingDate: DateTime(2026, 6, 1),
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );

      final tasks = ScheduleService.generateForCycle(
        cycle: cycle,
        areaHa: 0.5,
      );

      expect(tasks.length, greaterThanOrEqualTo(12));
      expect(tasks.first.dueDate, DateTime(2026, 5, 18));
      expect(tasks.last.dueDate, DateTime(2026, 6, 1).add(const Duration(days: 300)));
    });
  });

  group('DiagnosisService', () {
    test('mendeteksi dugaan teratas Tungau Merah dari gejala khas', () {
      final matches = DiagnosisService.diagnose({
        'daun_bercak_kuning_kecil',
        'jaring_halus_bawah_daun',
      });

      expect(matches, isNotEmpty);
      expect(matches.first.rule.id, 'tungau_merah');
      expect(matches.first.scorePercent, greaterThan(50));
    });
  });

  group('ReportService', () {
    test('menghitung untung rugi dan memformat laporan WhatsApp', () {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final farmer = FarmerProfile(
        id: 'f-1',
        name: 'Anto',
        farmerGroup: 'Kelompok Tani Dilang Puti',
        village: 'Dilang Puti',
        timezone: 'Asia/Makassar',
        updatedAt: nowIso,
      );
      final plot = Plot(
        id: 'p-1',
        farmerId: 'f-1',
        name: 'Kebun Utama',
        areaHa: 0.5,
        soilType: 'Ultisol',
        updatedAt: nowIso,
      );
      final cycle = PlantingCycle(
        id: 'c-1',
        plotId: 'p-1',
        name: 'MT 1 2026',
        variety: 'Manis Lokal',
        plantingDate: DateTime(2026, 1, 10),
        updatedAt: nowIso,
      );
      final txs = [
        FarmTransaction(
          id: 't-1',
          cycleId: 'c-1',
          type: 'expense',
          category: 'Pupuk & Dolomit',
          amountIdr: 2500000,
          txDate: DateTime(2026, 1, 12),
          updatedAt: nowIso,
        ),
        FarmTransaction(
          id: 't-2',
          cycleId: 'c-1',
          type: 'income',
          category: 'Panen Singkong',
          amountIdr: 12000000,
          weightKg: 8000,
          salesChannel: 'Jual Mentah (Tengkulak)',
          txDate: DateTime(2026, 10, 15),
          updatedAt: nowIso,
        ),
      ];

      final summary = ReportService.summarize(txs);
      expect(summary.totalExpense, 2500000);
      expect(summary.totalIncome, 12000000);
      expect(summary.netProfit, 9500000);
      expect(summary.totalHarvestKg, 8000);

      final waText = ReportService.formatWhatsAppReport(
        farmer: farmer,
        plot: plot,
        cycle: cycle,
        transactions: txs,
      );
      expect(waText, contains('Anto'));
      expect(waText, contains('Kebun Utama'));
      expect(waText, contains('UNTUNG BERSIH'));
    });
  });
}
