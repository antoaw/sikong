import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sikong/models/models.dart';
import 'package:sikong/services/bed_analysis_service.dart';
import 'package:sikong/services/business_calculator_service.dart';
import 'package:sikong/services/calculator_service.dart';
import 'package:sikong/services/diagnosis_service.dart';
import 'package:sikong/services/export_service.dart';
import 'package:sikong/services/report_service.dart';
import 'package:sikong/services/schedule_service.dart';
import 'package:sikong/utils/rupiah_input_formatter.dart';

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

  group('BusinessCalculatorService', () {
    test('membandingkan Jual Mentah, Keripik, dan Pakan/Silase dengan akurat',
        () {
      final comparison = BusinessCalculatorService.compare(
        freshHarvestKg: 1000,
        rawPricePerKg: 1800,
        chipsYieldPercent: 32,
        chipsPricePerKg: 28000,
        chipsProcessCostPerFreshKg: 2800,
      );

      expect(comparison.rawSale.grossRevenue, 1800000);
      expect(comparison.chipsSale.outputKg, 320);
      expect(comparison.chipsSale.netProfit, greaterThan(comparison.rawSale.netProfit));
      expect(comparison.bestScenario.name, contains('Keripik'));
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
      expect(
        tasks.last.dueDate,
        DateTime(2026, 6, 1).add(const Duration(days: 300)),
      );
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

  group('ReportService, ExportService & V1.2 Models', () {
    test(
        'menghitung untung rugi, inventaris, bibit, harga pembeli, kelompok, dan menghasilkan PDF + Excel valid',
        () async {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final farmer = FarmerProfile(
        id: 'f-1',
        name: 'Anto',
        farmerGroup: 'Kelompok Tani Dilang Puti',
        village: 'Dilang Puti',
        timezone: 'Asia/Makassar',
        totalLandHa: 0.5,
        username: 'anto',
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
      final inv = [
        InventoryItem(
          id: 'inv-1',
          name: 'Sprayer 16L',
          priceIdr: 350000,
          quantity: 2,
          condition: 'Baik',
          note: 'Siap pakai',
          updatedAt: nowIso,
        ),
      ];
      final seeds = [
        SeedStock(
          id: 'seed-1',
          seedType: 'Singkong Mentega',
          quantity: 500,
          origin: 'Kebun Sendiri',
          priceIdr: 500,
          condition: 'Sangat Baik (Sehat)',
          updatedAt: nowIso,
        ),
      ];
      final buyer = BuyerPrice(
        id: 'bp-1',
        buyerName: 'Tengkulak Pak Budi',
        productType: 'Umbi Mentah',
        pricePerKg: 1900,
        location: 'Bentian Besar',
        whatsappPhone: '08123456789',
        recordedAt: DateTime(2026, 10, 1),
        updatedAt: nowIso,
      );
      final member = GroupMember(
        id: 'gm-1',
        memberName: 'Pak Slamet',
        areaHa: 1.0,
        variety: 'UJ-5',
        plantingDate: DateTime(2026, 2, 1),
        estimatedHarvestTon: 20,
        updatedAt: nowIso,
      );

      expect(BuyerPrice.fromMap(buyer.toMap()).pricePerKg, 1900);
      expect(GroupMember.fromMap(member.toMap()).areaHa, 1.0);
      expect(inv.first.totalPriceIdr, 700000);
      expect(seeds.first.totalPriceIdr, 250000);

      final summary = ReportService.summarize(txs);
      expect(summary.totalExpense, 2500000);
      expect(summary.totalIncome, 12000000);
      expect(summary.netProfit, 9500000);

      final cyclePdf = await ExportService.generateCycleFinancePdf(
        farmer: farmer,
        plot: plot,
        cycle: cycle,
        transactions: txs,
      );
      expect(ascii.decode(cyclePdf.sublist(0, 4)), '%PDF');

      final fullPdf = await ExportService.generateFullReportPdf(
        farmer: farmer,
        plots: [plot],
        cycles: [cycle],
        transactions: txs,
        inventoryItems: inv,
        seedStocks: seeds,
        pestLogs: const [],
      );
      expect(ascii.decode(fullPdf.sublist(0, 4)), '%PDF');

      final fullXlsx = ExportService.generateFullReportExcel(
        farmer: farmer,
        plots: [plot],
        cycles: [cycle],
        transactions: txs,
        inventoryItems: inv,
        seedStocks: seeds,
        pestLogs: const [],
      );
      expect(fullXlsx[0], 0x50); // 'P'
      expect(fullXlsx[1], 0x4B); // 'K'
      final rawText = utf8.decode(fullXlsx, allowMalformed: true);
      expect(rawText, contains('TOTAL HARGA INVENTARIS'));
      expect(rawText, contains('Singkong Mentega'));
    });
  });

  group('RupiahInputFormatter & BedAnalysisService (v1.3)', () {
    test('memformat dan mem-parse angka Rupiah bertitik dengan benar', () {
      expect(RupiahInputFormatter.formatDigits('2500000'), '2.500.000');
      expect(RupiahInputFormatter.formatDigits('1800'), '1.800');
      expect(RupiahInputFormatter.parse('2.500.000'), 2500000);
      expect(RupiahInputFormatter.parse('Rp 350.000'), 350000);
    });

    test('membandingkan perlakuan bedengan Kompos vs Tanpa Pupuk', () {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final bed1 = PlantingBed(
        id: 'b-1',
        cycleId: 'c-1',
        bedName: 'Bedengan 1',
        plantCount: 100,
        seedVariety: 'Bibit A',
        fertilizerType: 'Pupuk Kompos / Kandang',
        fertilizerDetail: 'Kompos 2 karung',
        treatmentCostIdr: 120000,
        plantedDate: DateTime(2026, 12, 1),
        harvestedPlants: 100,
        harvestKg: 420,
        harvestPricePerKg: 1800,
        updatedAt: nowIso,
      );
      final bed2 = PlantingBed(
        id: 'b-2',
        cycleId: 'c-1',
        bedName: 'Bedengan 2',
        plantCount: 100,
        seedVariety: 'Bibit B',
        fertilizerType: 'Tanpa Pupuk (Kontrol)',
        treatmentCostIdr: 0,
        plantedDate: DateTime(2026, 12, 1),
        harvestedPlants: 100,
        harvestKg: 260,
        harvestPricePerKg: 1800,
        updatedAt: nowIso,
      );

      final report = BedAnalysisService.analyze([bed1, bed2]);
      expect(report.totalPlants, 200);
      expect(report.highestYieldBed?.id, 'b-1');
      expect(report.highestProfitBed?.id, 'b-1');
      expect(report.mostCostEfficientBed?.id, 'b-2');
      expect(bed1.kgPerPlant, closeTo(4.2, 0.001));
      expect(bed1.netProfitIdr, 636000);
      expect(bed2.netProfitIdr, 468000);
      expect(report.byVariety.length, 2);
      expect(report.byFertilizer.length, 2);
    });
  });

  group('Multi-Photo Attachments & PDF Visual Documentation (v1.4)', () {
    test('PhotoAttachment mendukung banyak foto, keterangan, dan kompatibel data lama', () {
      final now = DateTime(2026, 12, 11, 8, 30);
      final list = [
        PhotoAttachment(path: '/tmp/a.jpg', caption: 'Baru tanam', takenAt: now),
        PhotoAttachment(path: '/tmp/b.jpg', caption: 'Umur 3 bln', takenAt: now),
      ];
      final encoded = PhotoAttachment.encodeList(list);
      final decoded = PhotoAttachment.decodeList(encoded);
      expect(decoded.length, 2);
      expect(decoded[0].caption, 'Baru tanam');
      expect(decoded[1].path, '/tmp/b.jpg');

      // Fallback kompatibilitas data lama (hanya photo_path tunggal)
      final legacy = PhotoAttachment.decodeList(
        null,
        fallbackPath: '/tmp/lama.jpg',
        fallbackDate: now,
      );
      expect(legacy.length, 1);
      expect(legacy.first.path, '/tmp/lama.jpg');
    });

    test('PDF lengkap & siklus berhasil menyematkan foto terkompresi dan grafik', () async {
      final tempDir = await Directory.systemTemp.createTemp('sikong_pdf_test_');
      try {
        final testImg = img.Image(width: 800, height: 600);
        img.fill(testImg, color: img.ColorRgb8(46, 125, 50));
        final imgFile = File('${tempDir.path}/sample_bed.jpg');
        await imgFile.writeAsBytes(img.encodeJpg(testImg, quality: 85));

        final nowIso = DateTime.now().toUtc().toIso8601String();
        final photo = PhotoAttachment(
          path: imgFile.path,
          caption: 'Baru tanam 100 pokok',
          takenAt: DateTime(2026, 12, 11, 9, 0),
        );
        final farmer = FarmerProfile(
          id: 'f-1',
          name: 'Anto',
          farmerGroup: 'Kelompok Tani Dilang Puti',
          village: 'Dilang Puti',
          timezone: 'Asia/Makassar',
          photoPath: imgFile.path,
          totalLandHa: 0.5,
          username: 'anto',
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
          name: 'MT Des 2026',
          variety: 'Bibit A',
          plantingDate: DateTime(2026, 12, 1),
          updatedAt: nowIso,
        );
        final txs = [
          FarmTransaction(
            id: 'tx-1',
            cycleId: 'c-1',
            type: 'expense',
            category: 'Pupuk & Dolomit',
            amountIdr: 450000,
            txDate: DateTime(2026, 12, 2),
            photos: [photo.copyWith(caption: 'Nota pupuk')],
            updatedAt: nowIso,
          ),
          FarmTransaction(
            id: 'tx-2',
            cycleId: 'c-1',
            type: 'income',
            category: 'Panen Singkong',
            amountIdr: 2400000,
            weightKg: 1200,
            salesChannel: 'Jual Mentah (Tengkulak)',
            txDate: DateTime(2027, 9, 2),
            photos: [photo.copyWith(caption: 'Hasil panen')],
            updatedAt: nowIso,
          ),
        ];
        final beds = [
          PlantingBed(
            id: 'b-1',
            cycleId: 'c-1',
            bedName: 'Bedengan 1',
            plantCount: 100,
            seedVariety: 'Bibit A',
            fertilizerType: 'Pupuk Kompos / Kandang',
            treatmentCostIdr: 120000,
            plantedDate: DateTime(2026, 12, 1),
            harvestedPlants: 100,
            harvestKg: 420,
            photos: [photo, photo.copyWith(caption: 'Umur 3 bln')],
            updatedAt: nowIso,
          ),
        ];
        final inv = [
          InventoryItem(
            id: 'i-1',
            name: 'Cangkul Baja',
            priceIdr: 85000,
            quantity: 3,
            photos: [photo.copyWith(caption: 'Kondisi baik')],
            updatedAt: nowIso,
          ),
        ];
        final pests = [
          PestLog(
            id: 'pl-1',
            cycleId: 'c-1',
            observedAt: DateTime(2026, 12, 11),
            symptomIds: const ['daun_bercak_kuning_kecil'],
            suspectedPest: 'Tungau Merah',
            matchScore: 80,
            photos: [photo.copyWith(caption: 'Bawah daun')],
            aiLabel: 'tungau_merah',
            updatedAt: nowIso,
          ),
        ];

        // Uji round-trip serialization semua model dengan multi-foto
        expect(FarmTransaction.fromMap(txs.first.toMap()).photos.length, 1);
        expect(PlantingBed.fromMap(beds.first.toMap()).allPhotos.length, 2);
        expect(InventoryItem.fromMap(inv.first.toMap()).allPhotos.length, 1);
        expect(PestLog.fromMap(pests.first.toMap()).allPhotos.length, 1);

        final cyclePdf = await ExportService.generateCycleFinancePdf(
          farmer: farmer,
          plot: plot,
          cycle: cycle,
          transactions: txs,
          beds: beds,
        );
        expect(ascii.decode(cyclePdf.sublist(0, 4)), '%PDF');
        expect(cyclePdf.length, greaterThan(5000));

        final fullPdf = await ExportService.generateFullReportPdf(
          farmer: farmer,
          plots: [plot],
          cycles: [cycle],
          transactions: txs,
          inventoryItems: inv,
          seedStocks: const [],
          pestLogs: pests,
          beds: beds,
        );
        expect(ascii.decode(fullPdf.sublist(0, 4)), '%PDF');
        expect(fullPdf.length, greaterThan(8000));
      } finally {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
