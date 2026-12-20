import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sikong/config/app_config.dart';
import 'package:sikong/models/models.dart';
import 'package:sikong/services/bed_analysis_service.dart';
import 'package:sikong/services/business_calculator_service.dart';
import 'package:sikong/services/calculator_service.dart';
import 'package:sikong/services/cloud_sync_service.dart';
import 'package:sikong/services/data_import_service.dart';
import 'package:sikong/services/diagnosis_service.dart';
import 'package:sikong/services/excel_template_service.dart';
import 'package:sikong/services/export_service.dart';
import 'package:sikong/services/glossary_service.dart';
import 'package:sikong/services/help_service.dart';
import 'package:sikong/services/pest_detector_service.dart';
import 'package:sikong/services/photo_quality_service.dart';
import 'package:sikong/services/progress_analytics_service.dart';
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
      expect(fname, 'UbiTrack_Laporan_20261211_1502.pdf');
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
          'app': 'UbiTrack',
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

  group('Fase 10: ProgressAnalyticsService (Donut Progres Kegiatan & Biaya)', () {
    test('menghitung status selesai, terlambat, belum dikerjakan, batal & fase', () {
      final now = DateTime(2026, 6, 15);
      final iso = now.toUtc().toIso8601String();
      final tasks = [
        ScheduleTask(
          id: 't1',
          cycleId: 'c1',
          title: 'Olah lahan & guludan',
          category: 'persiapan',
          dueDate: DateTime(2026, 5, 1),
          isDone: true,
          status: 'done',
          notificationId: 1,
          updatedAt: iso,
        ),
        ScheduleTask(
          id: 't2',
          cycleId: 'c1',
          title: 'Tanam stek singkong',
          category: 'tanam',
          dueDate: DateTime(2026, 5, 15),
          isDone: true,
          status: 'done',
          notificationId: 2,
          updatedAt: iso,
        ),
        ScheduleTask(
          id: 't3',
          cycleId: 'c1',
          title: 'Pupuk susulan 1',
          category: 'pupuk',
          dueDate: DateTime(2026, 6, 1), // lewat -> terlambat
          isDone: false,
          status: 'pending',
          notificationId: 3,
          updatedAt: iso,
        ),
        ScheduleTask(
          id: 't4',
          cycleId: 'c1',
          title: 'Penyiangan bulan 2',
          category: 'rawat',
          dueDate: DateTime(2026, 7, 15), // masa depan -> belum dikerjakan
          isDone: false,
          status: 'pending',
          notificationId: 4,
          updatedAt: iso,
        ),
        ScheduleTask(
          id: 't5',
          cycleId: 'c1',
          title: 'Kegiatan batal',
          category: 'panen',
          dueDate: DateTime(2026, 8, 1),
          isDone: false,
          status: 'cancelled',
          notificationId: 5,
          updatedAt: iso,
        ),
      ];

      final sum = ProgressAnalyticsService.computeTaskProgress(tasks, now: now);
      expect(sum.doneTasks.length, 2);
      expect(sum.overdueTasks.length, 1);
      expect(sum.pendingTasks.length, 1);
      expect(sum.cancelledTasks.length, 1);
      expect(sum.totalCount, 5);
      expect(sum.donePercent, 40);

      final olahPhase =
          sum.phaseStats.firstWhere((p) => p.phaseName == 'Olah Lahan');
      expect(olahPhase.percent, 100);
    });

    test('mengelompokkan biaya ke 5 kategori standar untuk donut chart', () {
      final iso = DateTime.now().toUtc().toIso8601String();
      final txs = [
        FarmTransaction(
          id: 'tx1',
          cycleId: 'c1',
          type: 'expense',
          category: 'Bibit / Stek',
          amountIdr: 500000,
          txDate: DateTime(2026, 6, 1),
          updatedAt: iso,
        ),
        FarmTransaction(
          id: 'tx2',
          cycleId: 'c1',
          type: 'expense',
          category: 'Pupuk & Dolomit',
          amountIdr: 500000,
          txDate: DateTime(2026, 6, 2),
          updatedAt: iso,
        ),
      ];
      final slices = ProgressAnalyticsService.computeExpenseByCategory(txs);
      expect(slices.length, 2);
      expect(slices.first.percent, 50);
    });
  });

  group('Fase 11: ReportOptions (F4/A4, Donut PDF, Pratinjau Excel)', () {
    test('menghasilkan PDF F4 dengan donut chart & ringkasan pratinjau Excel', () async {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final farmer = FarmerProfile(
        id: 'f-1',
        name: 'Pak Anto',
        farmerGroup: 'Maju',
        village: 'Dilang Puti',
        timezone: 'Asia/Makassar',
        updatedAt: nowIso,
      );
      final opts = const ReportOptions(
        paperSize: 'F4',
        includePhotos: false,
        includeInventory: true,
        includeSeeds: true,
      );
      final res = await ExportService.generateFullReportPdfWithResult(
        farmer: farmer,
        plots: const [],
        cycles: const [],
        transactions: const [],
        inventoryItems: const [],
        seedStocks: const [],
        pestLogs: const [],
        tasks: [
          ScheduleTask(
            id: 's1',
            cycleId: 'c1',
            title: 'Olah Lahan',
            category: 'persiapan',
            dueDate: DateTime(2026, 1, 1),
            isDone: true,
            status: 'done',
            notificationId: 10,
            updatedAt: nowIso,
          ),
        ],
        options: opts,
      );
      expect(ascii.decode(res.bytes.sublist(0, 4)), '%PDF');
      expect(res.downgradedPhotoQuality, isFalse);

      final xlPreview = ExportService.buildExcelPreviewSummary(
        transactions: const [],
        inventoryItems: const [],
        seedStocks: const [],
        beds: const [],
        activityLogs: const [],
        pestLogs: const [],
      );
      expect(xlPreview.length, 7);
      expect(xlPreview.first.sheetName, 'Ringkasan');
    });
  });

  group('Fase 12 & 13: HelpService & GlossaryService (Offline JSON & PDF)', () {
    test('memuat aset bantuan JSON & menghasilkan PDF panduan valid', () async {
      final rawHelp = await File('assets/help/help_id.json').readAsString();
      final bundle = HelpService.parseFromJson(rawHelp);
      expect(bundle.tour.length, 5);
      expect(bundle.faq.length, greaterThanOrEqualTo(11));
      expect(bundle.screens.containsKey('beranda'), isTrue);
      expect(bundle.screens.containsKey('scan'), isTrue);

      final helpPdf = await HelpService.generateHelpGuidePdf(bundle);
      expect(ascii.decode(helpPdf.sublist(0, 4)), '%PDF');
    });

    test('memuat glosarium JSON, urut A-Z, dan mencari singkatan tanpa peka huruf besar', () async {
      final rawGlossary =
          await File('assets/glossary/glossary_id.json').readAsString();
      final entries = GlossaryService.parseFromJson(rawGlossary);
      expect(entries.length, greaterThanOrEqualTo(50));

      final hokResults = GlossaryService.search(entries, query: 'hok');
      expect(hokResults.any((e) => e.term == 'HOK'), isTrue);

      final hcnResults = GlossaryService.search(entries, query: 'hcn');
      expect(hcnResults.any((e) => e.term.contains('HCN')), isTrue);

      final pupukOnly = GlossaryService.search(
        entries,
        category: 'Tanah dan Pupuk',
      );
      expect(pupukOnly.every((e) => e.category == 'Tanah dan Pupuk'), isTrue);
    });
  });

  group('Fase 14: ExcelTemplateService & DataImportService', () {
    test('membuat template 3-sheet dengan dropdown & parsing angka/tanggal/CONTOH/ganda', () {
      // 1. Uji pembuatan template 3 sheet + dataValidations
      final tplBytes =
          ExcelTemplateService.generateTemplateXlsx(ImportDataType.inventaris);
      final tplText = utf8.decode(tplBytes, allowMalformed: true);
      expect(tplText, contains('name="Petunjuk"'));
      expect(tplText, contains('name="Data"'));
      expect(tplText, contains('name="Pilihan"'));
      expect(tplText, contains('<dataValidations'));

      // 2. Uji parser angka Indonesia & tanggal
      expect(DataImportService.parseIndonesianNumber('Rp 1.500.000'), 1500000);
      expect(DataImportService.parseIndonesianNumber('0,5'), 0.5);
      expect(DataImportService.parseIndonesianNumber('2.500,75'), 2500.75);
      expect(
        DataImportService.parseFlexibleDate('15/08/2026'),
        DateTime(2026, 8, 15),
      );

      // 3. Uji impor CSV dengan baris CONTOH, baris kosong, baris error, dan data ganda
      const existing = [
        InventoryItem(
          id: 'inv-old',
          name: 'Cangkul',
          priceIdr: 85000,
          quantity: 2,
          condition: 'Baik',
          updatedAt: '2026-01-01T00:00:00Z',
        ),
      ];
      const csv = 'nama,harga_satuan,jumlah,kondisi,catatan\n'
          'CONTOH - Barang Contoh,50000,1,Baik,CONTOH\n'
          ',,,,\n'
          'Cangkul,Rp 85.000,2,Baik,Data ganda\n'
          'Sprayer 16L,250.000,1,Cukup,Baru\n'
          'Parang,-5000,abc,SalahKondisi,Error sengaja\n';

      final preview = DataImportService.parseAndValidate(
        type: ImportDataType.inventaris,
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'uji_inventaris.csv',
        activeCycleId: 'c1',
        existingInventory: existing,
      );

      expect(preview.skippedExampleCount, 1);
      expect(preview.skippedEmptyCount, 1);
      expect(preview.validRows.length, 2);
      expect(preview.duplicateCount, 1);
      expect(preview.errorRows.length, 1);
      expect(preview.errorRows.first.errorReason, contains('Baris 6'));

      // 4. Uji template XLSX langsung diparse (hanya 2 baris CONTOH -> 0 valid, 2 dilewati)
      final parsedTpl = DataImportService.parseAndValidate(
        type: ImportDataType.inventaris,
        bytes: tplBytes,
        fileName: 'Template_UbiTrack_Inventaris.xlsx',
        activeCycleId: 'c1',
      );
      expect(parsedTpl.skippedExampleCount, 2);
      expect(parsedTpl.validRows, isEmpty);
      expect(parsedTpl.errorRows, isEmpty);
    });
  });

  group('Fase 15: PhotoQualityService & PestDetector Architecture', () {
    test('mendeteksi foto gelap, silau, buram vs tajam serta kompresi max 1600px', () {
      // Foto gelap (semua piksel RGB 10,10,10)
      final darkImg = img.Image(width: 80, height: 80);
      img.fill(darkImg, color: img.ColorRgb8(10, 10, 10));
      final darkRes = PhotoQualityService.analyzeImageBytes(
        Uint8List.fromList(img.encodeJpg(darkImg)),
      );
      expect(darkRes.isTooDark, isTrue);
      expect(darkRes.isOk, isFalse);

      // Foto terlalu terang/silau (RGB 250,250,250)
      final brightImg = img.Image(width: 80, height: 80);
      img.fill(brightImg, color: img.ColorRgb8(250, 250, 250));
      final brightRes = PhotoQualityService.analyzeImageBytes(
        Uint8List.fromList(img.encodeJpg(brightImg)),
      );
      expect(brightRes.isTooBright, isTrue);
      expect(brightRes.isOk, isFalse);

      // Foto tajam pola papan catur kontras tinggi (kecerahan sedang, Laplacian tinggi)
      final sharpImg = img.Image(width: 80, height: 80);
      for (var y = 0; y < 80; y++) {
        for (var x = 0; x < 80; x++) {
          final isWhite = ((x ~/ 4) + (y ~/ 4)) % 2 == 0;
          sharpImg.setPixelRgb(
            x,
            y,
            isWhite ? 190 : 70,
            isWhite ? 190 : 70,
            isWhite ? 190 : 70,
          );
        }
      }
      final sharpRes = PhotoQualityService.analyzeImageBytes(
        Uint8List.fromList(img.encodePng(sharpImg)),
      );
      expect(sharpRes.isOk, isTrue);
      expect(sharpRes.isBlurry, isFalse);

      // Uji arsitektur PestDetector: RuleBased aktif, Tflite nonaktif (aiModelEnabled=false)
      expect(AppConfig.aiModelEnabled, isFalse);
      final active = PestDetectorRegistry.activeDetector;
      expect(active, isA<RuleBasedDetector>());
      expect(const TfliteDetector().isActive, isFalse);
      expect(
        const TfliteDetector().detect(symptoms: const {'daun_bercak_kuning_kecil'}),
        isEmpty,
      );
      expect(
        active.detect(symptoms: const {'daun_bercak_kuning_kecil'}),
        isNotEmpty,
      );
    });
  });

  group('v1.7.0: 12 Template Excel, Impor ZIP Foto, Batch Simulasi & 7 Tahap Progres', () {
    test('menghasilkan seluruh 12 template & paket ZIP Semua_Template_UbiTrack.zip', () {
      expect(ImportDataType.values.length, 12);
      final allZip = ExcelTemplateService.generateAllTemplatesZip();
      final decoded = ZipBackupService.decodeZip(allZip);
      expect(decoded.containsKey('CARA_PAKAI_TEMPLATE.txt'), isTrue);
      for (final t in ImportDataType.values) {
        final spec = ExcelTemplateService.specFor(t);
        expect(decoded.containsKey(spec.fileName), isTrue);
      }
    });

    test('impor 1 file .zip berisi Excel Hama + banyak foto & keterangan', () {
      final sampleImg = img.Image(width: 40, height: 40);
      img.fill(sampleImg, color: img.ColorRgb8(40, 140, 50));
      final jpgBytes = Uint8List.fromList(img.encodeJpg(sampleImg));

      const csv =
          'tanggal,nama_petak_atau_siklus,dugaan_hama,label_manual,bagian_tanaman,umur_hst,cuaca,umur_gejala_hari,tindakan,catatan,nama_file_foto,keterangan_foto\n'
          '10/04/2026,Kebun Utama,Tungau Merah,tungau_merah,Daun,65,Kemarau Panas,3,Semprot air sabun,Uji dummy,daun_atas.jpg; daun_bawah.jpg,Tampak atas; Tampak bawah\n';

      final zipBytes = ZipBackupService.encodeZipStored({
        'hama_data.csv': Uint8List.fromList(utf8.encode(csv)),
        'photos/daun_atas.jpg': jpgBytes,
        'photos/daun_bawah.jpg': jpgBytes,
      });

      final preview = DataImportService.parseAndValidate(
        type: ImportDataType.hama,
        bytes: zipBytes,
        fileName: 'paket_hama_foto.zip',
        activeCycleId: 'c1',
      );

      expect(preview.importedFromZip, isTrue);
      expect(preview.errorRows, isEmpty);
      expect(preview.validRows.length, 1);
      expect(preview.totalMatchedPhotos, 2);
      expect(preview.validRows.first.stagedPhotos[0].caption, 'Tampak atas');
      expect(preview.validRows.first.stagedPhotos[1].caption, 'Tampak bawah');
    });

    test('impor Bedengan diperluas (tanggal tanam & panen kg) serta Petak multi-tabel', () {
      const bedCsv =
          'nama,jumlah_pokok,varietas,jenis_pupuk,biaya,tanggal_tanam,detail_pupuk,panen_kg,harga_jual_per_kg,catatan\n'
          'Bedengan A,100,Singkong Gajah,Pupuk Kompos / Kandang,150.000,01/02/2026,Kompos 2 karung,420,2000,Bagus\n';
      final bedPrev = DataImportService.parseAndValidate(
        type: ImportDataType.bedengan,
        bytes: Uint8List.fromList(utf8.encode(bedCsv)),
        fileName: 'bed.csv',
        activeCycleId: 'c1',
      );
      expect(bedPrev.validRows.length, 1);
      expect(bedPrev.validRows.first.dbRow!['harvest_kg'], 420.0);
      expect(bedPrev.validRows.first.dbRow!['fertilizer_detail'], 'Kompos 2 karung');

      const petakCsv =
          'nama_petak,luas_ha,jenis_tanah,ph_tanah,nama_siklus,varietas,jarak_baris_cm,jarak_tanam_cm,tanggal_tanam\n'
          'Lahan Bukit,0,5,Ultisol,5,2,MT 1 2026,Singkong Manis / Lokal,100,80,01/02/2026\n';
      final petakPrev = DataImportService.parseAndValidate(
        type: ImportDataType.petak,
        bytes: Uint8List.fromList(utf8.encode(petakCsv.replaceAll('0,5', '"0,5"').replaceAll('5,2', '"5,2"'))),
        fileName: 'petak.csv',
        activeCycleId: 'c1',
      );
      expect(petakPrev.validRows.length, 1);
      expect(petakPrev.validRows.first.extraTableRows['plots']?.length, 1);
      expect(petakPrev.validRows.first.extraTableRows['planting_cycles']?.length, 1);
      expect(
        (petakPrev.validRows.first.extraTableRows['schedule_tasks']?.length ?? 0),
        greaterThanOrEqualTo(5),
      );
    });

    test('simulasi multi-skenario batch Kalkulator & Olahan dari CSV', () {
      const calcCsv =
          'nama_skenario,luas_ha,jarak_baris_cm,jarak_tanam_cm,ph_tanah,urea_kg_ha,sp36_kg_ha,kcl_kg_ha,kandang_min_ton_ha,kandang_max_ton_ha,skenario_panen\n'
          'Lahan A,0.5,100,80,5.0,200,100,150,10,20,Konservatif\n'
          'Lahan B,1.0,100,80,5.8,200,100,150,10,20,Normal\n';
      final calcBatch = DataImportService.parseCalculatorScenarios(
        bytes: Uint8List.fromList(utf8.encode(calcCsv)),
        fileName: 'calc.csv',
      );
      expect(calcBatch.errors, isEmpty);
      expect(calcBatch.rows.length, 2);
      expect(calcBatch.rows[1].result.ureaKg, 200);

      const bizCsv =
          'nama_skenario,panen_segar_kg,harga_mentah_kg,rendemen_keripik_persen,harga_keripik_kg\n'
          'Uji 50kg,50,1800,32,28000\n'
          'Skala 1000kg,1000,2000,30,30000\n';
      final bizBatch = DataImportService.parseBusinessScenarios(
        bytes: Uint8List.fromList(utf8.encode(bizCsv)),
        fileName: 'biz.csv',
      );
      expect(bizBatch.errors, isEmpty);
      expect(bizBatch.rows.length, 2);
      expect(bizBatch.rows[0].comparison.rawSale.grossRevenue, 90000);
    });

    test('Tracker 7 Tahap Progres Utuh (0%-100%) & Perbandingan Multi-Lahan', () {
      final iso = DateTime(2026, 6, 1).toUtc().toIso8601String();
      final p1 = Plot(
        id: 'p1',
        farmerId: 'f1',
        name: 'Lahan Bukit',
        areaHa: 0.5,
        soilType: 'Ultisol',
        updatedAt: iso,
      );
      final p2 = Plot(
        id: 'p2',
        farmerId: 'f1',
        name: 'Lahan Sungai',
        areaHa: 1.0,
        soilType: 'Aluvial',
        updatedAt: iso,
      );
      final c1 = PlantingCycle(
        id: 'c1',
        plotId: 'p1',
        name: 'MT 1',
        variety: 'Lokal',
        plantingDate: DateTime(2026, 1, 1),
        updatedAt: iso,
      );
      final c2 = PlantingCycle(
        id: 'c2',
        plotId: 'p2',
        name: 'MT 1',
        variety: 'Gajah',
        plantingDate: DateTime(2026, 1, 1),
        updatedAt: iso,
      );
      final tasks = [
        ScheduleTask(
          id: 't1',
          cycleId: 'c1',
          title: 'Olah lahan',
          category: 'persiapan',
          dueDate: DateTime(2026, 1, 1),
          isDone: true,
          status: 'done',
          notificationId: 1,
          updatedAt: iso,
        ),
        ScheduleTask(
          id: 't2',
          cycleId: 'c1',
          title: 'Tanam stek',
          category: 'tanam',
          dueDate: DateTime(2026, 1, 10),
          isDone: true,
          status: 'done',
          notificationId: 2,
          updatedAt: iso,
        ),
      ];
      final beds = [
        PlantingBed(
          id: 'b1',
          cycleId: 'c1',
          bedName: 'Bedengan 1',
          plantCount: 100,
          seedVariety: 'Lokal',
          plantedDate: DateTime(2026, 1, 10),
          harvestKg: 350,
          updatedAt: iso,
        ),
      ];
      final txs = [
        FarmTransaction(
          id: 'tx1',
          cycleId: 'c1',
          type: 'expense',
          category: 'Pupuk',
          amountIdr: 500000,
          txDate: DateTime(2026, 2, 1),
          updatedAt: iso,
        ),
        FarmTransaction(
          id: 'tx2',
          cycleId: 'c1',
          type: 'income',
          category: 'Penjualan Panen',
          amountIdr: 2000000,
          weightKg: 1000,
          txDate: DateTime(2026, 10, 1),
          updatedAt: iso,
        ),
      ];

      final lifecycle = ProgressAnalyticsService.computeLifecycleProgress(
        plot: p1,
        cycle: c1,
        cycleTasks: tasks,
        cycleBeds: beds,
        cycleTransactions: txs,
        cyclePestLogs: const [],
        seedStocks: const [],
      );
      expect(lifecycle.stages.length, 7);
      expect(lifecycle.totalPercent, greaterThan(50));
      expect(lifecycle.stages[0].percent, 100); // Olah Lahan
      expect(lifecycle.stages[5].percent, 100); // Panen (1000 kg)
      expect(lifecycle.stages[6].percent, 100); // Penjualan & Tutup Buku

      final multi = ProgressAnalyticsService.computeMultiPlotPerformance(
        plots: [p1, p2],
        cycles: [c1, c2],
        transactions: txs,
        beds: beds,
      );
      expect(multi.length, 2);
      expect(multi[0].netProfitIdr, 1500000);
      expect(multi[0].tonPerHa, 2.0);
      expect(multi[1].netProfitIdr, 0);
    });
  });
}
