import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sikong/config/app_config.dart';
import 'package:sikong/models/models.dart';
import 'package:sikong/services/bed_analysis_service.dart';
import 'package:sikong/services/business_calculator_service.dart';
import 'package:sikong/services/calculator_service.dart';
import 'package:sikong/services/cloud_sync_service.dart';
import 'package:sikong/services/diagnosis_service.dart';
import 'package:sikong/services/export_service.dart';
import 'package:sikong/services/schedule_service.dart';
import 'package:sikong/services/zip_backup_service.dart';
import 'package:sikong/utils/rupiah_input_formatter.dart';

void main() {
  group('Fase 1 & 4: CalculatorService (3 skenario panen, dosis kustom, HOK)', () {
    test('menghitung populasi, pupuk, 3 skenario panen & HOK akurat untuk 0,5 ha', () {
      final result = CalculatorService.calculate(
        areaHa: 0.5,
        spacingRowCm: 100,
        spacingColCm: 80,
        soilPh: 5.0,
      );

      expect(result.populationPerHa, 12500);
      expect(result.baseCuttings, 6250);
      expect(result.ureaKg, 100.0);
      expect(result.sp36Kg, 50.0);
      expect(result.kclKg, 75.0);
      expect(result.dolomiteMinKg, 500.0);
      expect(result.dolomiteMaxKg, 1000.0);
      expect(result.manureMinTon, 5.0);
      expect(result.manureMaxTon, 10.0);

      // Default skenario Konservatif: 10-15 ton/ha -> 5.0-7.5 ton untuk 0.5 ha
      expect(result.selectedScenario, HarvestScenario.konservatif);
      expect(result.estimatedHarvestMinTon, 5.0);
      expect(result.estimatedHarvestMaxTon, 7.5);
      expect(result.harvestScenarios.length, 3);
      expect(result.harvestScenarios[1].minTonForArea, 7.5); // Normal 15-20 t/ha
      expect(result.harvestScenarios[2].maxTonForArea, 12.5); // Optimis 20-25 t/ha

      // HOK untuk 0.5 ha (20+12+18+25 = 75 HOK/ha -> 37.5 HOK)
      expect(result.laborHok.totalHok, closeTo(37.5, 0.001));
    });

    test('mendukung perubahan dosis pupuk, jarak tanam, skenario Optimis & HOK kustom', () {
      final result = CalculatorService.calculate(
        areaHa: 1.0,
        spacingRowCm: 100,
        spacingColCm: 100,
        soilPh: 6.5,
        scenario: HarvestScenario.optimis,
        ureaKgPerHa: 250,
        hokLandPrepPerHa: 15,
        hokPlantingPerHa: 10,
        hokWeedingPerHa: 15,
        hokHarvestPerHa: 20,
      );
      expect(result.populationPerHa, 10000);
      expect(result.ureaKg, 250.0);
      expect(result.dolomiteMinKg, 0.0);
      expect(result.dolomiteMaxKg, 300.0);
      expect(result.estimatedHarvestMinTon, 20.0);
      expect(result.estimatedHarvestMaxTon, 25.0);
      expect(result.laborHok.totalHok, 60.0);
    });
  });

  group('Fase 4: BusinessCalculatorService (biaya lengkap, tenaga sendiri, risiko pasar, HCN)', () {
    test('menghitung biaya keripik lengkap, risiko 10% tak laku, tenaga sendiri & laba/jam', () {
      final comparison = BusinessCalculatorService.compare(
        freshHarvestKg: 1000,
        rawPricePerKg: 1800,
        chipsYieldPercent: 32,
        chipsPricePerKg: 28000,
        chipsLaborCostPerFreshKg: 1200,
        chipsCookingOilCostPerFreshKg: 1500,
        chipsPackagingCostPerFreshKg: 700,
        chipsFuelCostPerFreshKg: 500,
        chipsPermitCostTotal: 150000,
        unsoldRiskPercent: 10,
        ownWorkDaysChips: 8,
        ownDailyWageIdr: 100000,
      );

      // Output keripik = 320 kg, terjual 90% = 288 kg -> omzet 288 * 28.000 = 8.064.000
      expect(comparison.chipsSale.outputKg, closeTo(320, 0.01));
      expect(comparison.chipsSale.soldOutputKg, closeTo(288, 0.01));
      expect(comparison.chipsSale.grossRevenue, closeTo(8064000, 0.01));
      // Biaya olah = 1000 * (1200+1500+700+500) + 150.000 = 4.050.000
      expect(comparison.chipsSale.processingCost, closeTo(4050000, 0.01));
      // Laba sebelum tenaga sendiri = 4.014.000; tenaga sendiri 8 * 100.000 = 800.000
      expect(comparison.chipsSale.netProfitBeforeOwnLabor, closeTo(4014000, 0.01));
      expect(comparison.chipsSale.ownLaborValue, closeTo(800000, 0.01));
      expect(comparison.chipsSale.netProfit, closeTo(3214000, 0.01));
      expect(comparison.chipsSale.profitPerWorkHour, closeTo(3214000 / 64.0, 0.01));
      expect(comparison.showChipsRiskWarning, isTrue);
      expect(comparison.chipsRiskWarning, contains('50 kg'));
      expect(comparison.hcnSafetyWarning, contains('HCN'));
    });
  });

  group('Fase 1 & 5: ScheduleService & Pembersihan Nama Varietas', () {
    test('membersihkan (cek PPL) dari nama varietas & membuat jadwal penyiangan/babi hutan', () {
      expect(
        AppConfig.cleanVarietyName('Singkong Manis / Lokal (cek PPL)'),
        'Singkong Manis / Lokal',
      );
      final cycle = PlantingCycle(
        id: 'cycle-1',
        plotId: 'plot-1',
        name: 'MT 1 2026',
        variety: AppConfig.cleanVarietyName('Singkong Manis / Lokal (cek PPL)'),
        plantingDate: DateTime(2026, 6, 1),
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );

      final tasks = ScheduleService.generateForCycle(
        cycle: cycle,
        areaHa: 0.5,
      );

      expect(tasks.length, greaterThanOrEqualTo(12));
      expect(tasks.first.dueDate, DateTime(2026, 5, 18)); // H-14 olah lahan
      expect(tasks.any((t) => t.title.toLowerCase().contains('penyiangan')), isTrue);
      expect(tasks.any((t) => t.title.toLowerCase().contains('babi hutan')), isTrue);
      expect(
        tasks.last.dueDate,
        DateTime(2026, 6, 1).add(const Duration(days: 300)),
      );

      // Uji tanggal realisasi (completedAt) terpisah dari dueDate
      final doneTask = tasks.first.copyWith(
        isDone: true,
        completedAt: DateTime(2026, 5, 15),
      );
      final parsed = ScheduleTask.fromMap(doneTask.toMap());
      expect(parsed.dueDate, DateTime(2026, 5, 18));
      expect(parsed.completedAt, DateTime(2026, 5, 15));
    });
  });

  group('Fase 6: DiagnosisService & Flag AI Model', () {
    test('mendeteksi Tungau Merah & Kutu Putih serta aiModelEnabled default false', () {
      expect(AppConfig.aiModelEnabled, isFalse);

      final mite = DiagnosisService.diagnose({
        'daun_bercak_kuning_kecil',
        'jaring_halus_bawah_daun',
      });
      expect(mite.first.rule.id, 'tungau_merah');

      final mealybug = DiagnosisService.diagnose({
        'lapisan_putih_kapas',
        'embun_jelaga_semut',
      });
      expect(mealybug.first.rule.id, 'kutu_putih');
    });
  });

  group('Fase 2: PDF ASCII Safety, Nama File, Opsi Foto & Excel 7 Sheet', () {
    test('sanitizer PDF menghapus karakter Unicode kotak & nama file sesuai format', () {
      final cleaned = ExportService.sanitizePdfText(
        'Bedengan 1 • 100 pokok – Kompos ±2 karung • 500 m²',
      );
      expect(cleaned.contains('•'), isFalse);
      expect(cleaned.contains('–'), isFalse);
      expect(cleaned.contains('±'), isFalse);
      expect(cleaned, contains('Bedengan 1 - 100 pokok - Kompos +/-2 karung'));

      final fname = ExportService.buildReportFileName(
        'pdf',
        now: DateTime(2026, 12, 11, 15, 2),
      );
      expect(fname, 'SiKong_Laporan_20261211_1502.pdf');
    });

    test('ekspor PDF (dengan & tanpa foto) dan Excel 7 sheet valid tanpa error', () async {
      final tempDir = await Directory.systemTemp.createTemp('sikong_v15_pdf_');
      try {
        final testImg = img.Image(width: 800, height: 600);
        img.fill(testImg, color: img.ColorRgb8(46, 125, 50));
        final imgFile = File('${tempDir.path}/bed1.jpg');
        await imgFile.writeAsBytes(img.encodeJpg(testImg, quality: 85));

        final nowIso = DateTime.now().toUtc().toIso8601String();
        final photo = PhotoAttachment(
          path: imgFile.path,
          caption: 'Umur 3 bulan • subur',
          takenAt: DateTime(2026, 12, 11, 15, 2),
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
          variety: 'Singkong Manis / Lokal',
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
            buyerName: 'Pak Budi',
            txDate: DateTime(2027, 9, 2),
            photos: [photo.copyWith(caption: 'Panen 1.2 ton')],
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
            photos: [photo],
            updatedAt: nowIso,
          ),
          PlantingBed(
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
            manualLabel: 'tungau_merah',
            plantPart: 'Daun',
            plantAgeDays: 45,
            weather: 'Kemarau Panas',
            symptomAgeDays: 3,
            photos: [photo],
            updatedAt: nowIso,
          ),
        ];
        final acts = [
          ActivityLogEntry(
            id: 'a-1',
            timestamp: DateTime(2026, 12, 11, 15, 2),
            category: 'inventaris',
            action: 'tambah',
            title: 'Tambah inventaris: Sprayer 16L',
            detail: '2 unit • Baik',
            updatedAt: nowIso,
          ),
        ];

        final pdfWithPhotos = await ExportService.generateFullReportPdf(
          farmer: farmer,
          plots: [plot],
          cycles: [cycle],
          transactions: txs,
          inventoryItems: const [],
          seedStocks: const [],
          pestLogs: pests,
          beds: beds,
          activityLogs: acts,
          includePhotos: true,
          photoQuality: 'hemat',
        );
        expect(ascii.decode(pdfWithPhotos.sublist(0, 4)), '%PDF');

        final pdfNoPhotos = await ExportService.generateFullReportPdf(
          farmer: farmer,
          plots: [plot],
          cycles: [cycle],
          transactions: txs,
          inventoryItems: const [],
          seedStocks: const [],
          pestLogs: pests,
          beds: beds,
          activityLogs: acts,
          includePhotos: false,
        );
        expect(ascii.decode(pdfNoPhotos.sublist(0, 4)), '%PDF');
        expect(pdfWithPhotos.length, greaterThan(pdfNoPhotos.length));

        final xlsx = ExportService.generateFullReportExcel(
          farmer: farmer,
          plots: [plot],
          cycles: [cycle],
          transactions: txs,
          inventoryItems: const [],
          seedStocks: const [],
          pestLogs: pests,
          beds: beds,
          activityLogs: acts,
        );
        expect(xlsx[0], 0x50); // P
        expect(xlsx[1], 0x4B); // K
        final rawText = utf8.decode(xlsx, allowMalformed: true);
        expect(rawText, contains('name="Ringkasan"'));
        expect(rawText, contains('name="Keuangan"'));
        expect(rawText, contains('name="Inventaris"'));
        expect(rawText, contains('name="Bibit"'));
        expect(rawText, contains('name="Bedengan"'));
        expect(rawText, contains('name="Aktivitas"'));
        expect(rawText, contains('name="Hama"'));
        expect(rawText, contains('xl/styles.xml'));
        expect(rawText, contains('Sudah Panen'));
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    });
  });

  group('Fase 3: Backup & Restore ZIP (data & foto identik sebelum/sesudah)', () {
    test('round-trip backup .zip lalu inspect & restore menghasilkan data + foto identik', () async {
      final tempDir = await Directory.systemTemp.createTemp('sikong_zip_test_');
      try {
        final origPhoto = File('${tempDir.path}/kebun_asli.jpg');
        final sampleBytes = List<int>.generate(256, (i) => i);
        await origPhoto.writeAsBytes(sampleBytes);

        final origData = <String, dynamic>{
          'app': 'SiKong',
          'app_version': '1.5.0',
          'schema_version': AppConfig.dbSchemaVersion,
          'exported_at': '2026-12-11T10:00:00Z',
          'farmers': [
            {
              'id': 'f-1',
              'name': 'Anto',
              'photo_path': origPhoto.path,
              'updated_at': '2026-12-11T10:00:00Z',
            }
          ],
          'plots': [
            {'id': 'p-1', 'farmer_id': 'f-1', 'name': 'Petak A', 'area_ha': 0.5}
          ],
          'planting_cycles': [
            {'id': 'c-1', 'plot_id': 'p-1', 'name': 'MT 1', 'variety': 'Lokal'}
          ],
          'beds': [
            {
              'id': 'b-1',
              'cycle_id': 'c-1',
              'bed_name': 'Bedengan 1',
              'plant_count': 100,
              'photo_path': origPhoto.path,
              'photos_json': jsonEncode([
                {
                  'path': origPhoto.path,
                  'caption': 'Baru tanam',
                  'taken_at': '2026-12-11T10:00:00Z',
                }
              ]),
            }
          ],
          'transactions': [
            {
              'id': 'tx-1',
              'cycle_id': 'c-1',
              'type': 'expense',
              'category': 'Pupuk & Dolomit',
              'amount_idr': 350000.0,
              'tx_date': '2026-12-11T10:00:00Z',
              'updated_at': '2026-12-11T10:00:00Z',
            }
          ],
        };

        final zipBytes = await ZipBackupService.buildZipBackupBytes(origData);
        final summary = ZipBackupService.inspectZipBackupBytes(zipBytes);

        expect(summary.plotCount, 1);
        expect(summary.cycleCount, 1);
        expect(summary.bedCount, 1);
        expect(summary.transactionCount, 1);
        expect(summary.photoCount, 1);

        final restoreDir = Directory('${tempDir.path}/restored_photos');
        final restoredMap = await ZipBackupService.materializeBackupPhotos(
          summary,
          targetPhotoDir: restoreDir,
        );

        final restoredFarmer = (restoredMap['farmers'] as List).first as Map;
        final restoredPhotoPath = restoredFarmer['photo_path'] as String;
        expect(File(restoredPhotoPath).existsSync(), isTrue);
        expect(await File(restoredPhotoPath).readAsBytes(), equals(sampleBytes));

        final restoredTx = (restoredMap['transactions'] as List).first as Map;
        expect(restoredTx['amount_idr'], 350000.0);
        expect(restoredTx['category'], 'Pupuk & Dolomit');
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    });
  });

  group('Fase 7 & 8: Resolusi Konflik Sync & Kompatibilitas Data v1.4.0 -> v1.5.0', () {
    test('aturan updated_at terbaru menang pada konflik sinkronisasi', () {
      final winnerRemote = CloudSyncService.resolveRowConflict(
        localRow: {'id': '1', 'updated_at': '2026-12-10T08:00:00Z'},
        remoteRow: {'id': '1', 'updated_at': '2026-12-11T09:00:00Z'},
      );
      expect(winnerRemote, ConflictWinner.remote);

      final winnerLocal = CloudSyncService.resolveRowConflict(
        localRow: {'id': '1', 'updated_at': '2026-12-11T12:00:00Z'},
        remoteRow: {'id': '1', 'updated_at': '2026-12-11T09:00:00Z'},
      );
      expect(winnerLocal, ConflictWinner.local);
    });

    test('data skema v1.4.0 (tanpa kolom baru v6) terbaca utuh tanpa data hilang', () {
      // Simulasi baris dari database v1.4.0 (tanpa completed_at, buyer_name, manual_label, deleted_at)
      final legacyFarmer = FarmerProfile.fromMap({
        'id': 'f-legacy',
        'name': 'Anto',
        'farmer_group': 'Kelompok Tani Dilang Puti',
        'village': 'Dilang Puti',
        'timezone': 'Asia/Makassar',
        'total_land_ha': 0.5,
        'username': 'anto',
        'password_hash': 'hash123',
        'require_login': 1,
        'updated_at': '2026-12-01T00:00:00Z',
      });
      expect(legacyFarmer.name, 'Anto');
      expect(legacyFarmer.deletedAt, isNull);

      final legacyCycle = PlantingCycle.fromMap({
        'id': 'c-legacy',
        'plot_id': 'p-1',
        'name': 'MT 1',
        'variety': 'Singkong Manis / Lokal (cek PPL)',
        'planting_date': '2026-12-01T00:00:00Z',
        'updated_at': '2026-12-01T00:00:00Z',
      });
      expect(legacyCycle.variety, 'Singkong Manis / Lokal');

      final legacyTask = ScheduleTask.fromMap({
        'id': 't-legacy',
        'cycle_id': 'c-legacy',
        'title': 'Olah lahan',
        'due_date': '2026-11-17T00:00:00Z',
        'is_done': 1,
        'notification_id': 123,
        'updated_at': '2026-12-01T00:00:00Z',
      });
      expect(legacyTask.isDone, isTrue);
      expect(legacyTask.completedAt, isNull);

      final legacyTx = FarmTransaction.fromMap({
        'id': 'tx-legacy',
        'cycle_id': 'c-legacy',
        'type': 'income',
        'category': 'Panen Singkong',
        'amount_idr': 5000000,
        'weight_kg': 2500,
        'tx_date': '2026-12-01T00:00:00Z',
        'updated_at': '2026-12-01T00:00:00Z',
      });
      expect(legacyTx.buyerName, '');
      expect(legacyTx.amountIdr, 5000000);

      final legacyPest = PestLog.fromMap({
        'id': 'pl-legacy',
        'cycle_id': 'c-legacy',
        'observed_at': '2026-12-01T00:00:00Z',
        'suspected_pest': 'Tungau Merah',
        'photo_path': '/tmp/old.jpg',
        'updated_at': '2026-12-01T00:00:00Z',
      });
      expect(legacyPest.allPhotos.length, 1);
      expect(legacyPest.manualLabel, '');
      expect(legacyPest.plantAgeDays, 0);
    });
  });

  group('RupiahInputFormatter & BedAnalysisService', () {
    test('format Rupiah bertitik & analisis perbandingan bedengan akurat', () {
      expect(RupiahInputFormatter.formatDigits('2500000'), '2.500.000');
      expect(RupiahInputFormatter.parse('Rp 350.000'), 350000);

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final b1 = PlantingBed(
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
        updatedAt: nowIso,
      );
      final b2 = PlantingBed(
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
        updatedAt: nowIso,
      );
      final report = BedAnalysisService.analyze([b1, b2]);
      expect(report.highestProfitBed?.id, 'b-1');
      expect(report.mostCostEfficientBed?.id, 'b-2');
    });
  });
}
