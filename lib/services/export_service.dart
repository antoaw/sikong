import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data' show BytesBuilder;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../config/app_config.dart';
import '../models/models.dart';
import 'bed_analysis_service.dart';
import 'progress_analytics_service.dart';
import 'report_service.dart';

class ReportOptions {
  final bool includeProfile;
  final bool includeFinanceSummary;
  final bool includePlotsCycles;
  final bool includeInventory;
  final bool includeSeeds;
  final bool includeTransactions;
  final bool includeBeds;
  final bool includeActivityLogs;
  final bool includePestLogs;
  final bool includePhotos;
  final String photoQuality; // 'hemat' | 'standar'
  final String dateRangeMode; // 'all' | 'this_month' | 'custom'
  final DateTime? startDate;
  final DateTime? endDate;
  final String paperSize; // 'A4' | 'F4'

  const ReportOptions({
    this.includeProfile = true,
    this.includeFinanceSummary = true,
    this.includePlotsCycles = true,
    this.includeInventory = true,
    this.includeSeeds = true,
    this.includeTransactions = true,
    this.includeBeds = true,
    this.includeActivityLogs = true,
    this.includePestLogs = true,
    this.includePhotos = true,
    this.photoQuality = 'hemat',
    this.dateRangeMode = 'all',
    this.startDate,
    this.endDate,
    this.paperSize = 'A4',
  });

  PdfPageFormat get pageFormat {
    if (paperSize.toUpperCase() == 'F4') {
      return const PdfPageFormat(
        215 * PdfPageFormat.mm,
        330 * PdfPageFormat.mm,
      );
    }
    return PdfPageFormat.a4;
  }

  bool matchesDate(DateTime dt) {
    if (dateRangeMode == 'all') return true;
    final day = DateTime(dt.year, dt.month, dt.day);
    if (dateRangeMode == 'this_month') {
      final now = DateTime.now();
      return dt.year == now.year && dt.month == now.month;
    }
    if (startDate != null) {
      final s = DateTime(startDate!.year, startDate!.month, startDate!.day);
      if (day.isBefore(s)) return false;
    }
    if (endDate != null) {
      final e = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (day.isAfter(e)) return false;
    }
    return true;
  }

  Map<String, dynamic> toMap() => {
        'includeProfile': includeProfile,
        'includeFinanceSummary': includeFinanceSummary,
        'includePlotsCycles': includePlotsCycles,
        'includeInventory': includeInventory,
        'includeSeeds': includeSeeds,
        'includeTransactions': includeTransactions,
        'includeBeds': includeBeds,
        'includeActivityLogs': includeActivityLogs,
        'includePestLogs': includePestLogs,
        'includePhotos': includePhotos,
        'photoQuality': photoQuality,
        'dateRangeMode': dateRangeMode,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'paperSize': paperSize,
      };

  factory ReportOptions.fromMap(Map<String, dynamic> m) => ReportOptions(
        includeProfile: (m['includeProfile'] as bool?) ?? true,
        includeFinanceSummary: (m['includeFinanceSummary'] as bool?) ?? true,
        includePlotsCycles: (m['includePlotsCycles'] as bool?) ?? true,
        includeInventory: (m['includeInventory'] as bool?) ?? true,
        includeSeeds: (m['includeSeeds'] as bool?) ?? true,
        includeTransactions: (m['includeTransactions'] as bool?) ?? true,
        includeBeds: (m['includeBeds'] as bool?) ?? true,
        includeActivityLogs: (m['includeActivityLogs'] as bool?) ?? true,
        includePestLogs: (m['includePestLogs'] as bool?) ?? true,
        includePhotos: (m['includePhotos'] as bool?) ?? true,
        photoQuality: (m['photoQuality'] as String?) ?? 'hemat',
        dateRangeMode: (m['dateRangeMode'] as String?) ?? 'all',
        startDate: m['startDate'] is String
            ? DateTime.tryParse(m['startDate'] as String)
            : null,
        endDate: m['endDate'] is String
            ? DateTime.tryParse(m['endDate'] as String)
            : null,
        paperSize: (m['paperSize'] as String?) ?? 'A4',
      );
}

class PdfReportBuildResult {
  final Uint8List bytes;
  final bool downgradedPhotoQuality;
  final int embeddedPhotoCount;

  const PdfReportBuildResult({
    required this.bytes,
    required this.downgradedPhotoQuality,
    required this.embeddedPhotoCount,
  });
}

class ExcelSheetPreviewInfo {
  final String sheetName;
  final int rowCount;

  const ExcelSheetPreviewInfo({
    required this.sheetName,
    required this.rowCount,
  });
}

class _PdfDonutItem {
  final String code;
  final String label;
  final double value;
  final PdfColor color;
  final String detail;

  const _PdfDonutItem({
    required this.code,
    required this.label,
    required this.value,
    required this.color,
    required this.detail,
  });
}

class _PdfPhotoCard {
  final String title;
  final String subtitle;
  final pw.MemoryImage image;

  const _PdfPhotoCard({
    required this.title,
    required this.subtitle,
    required this.image,
  });
}

class ExportService {
  ExportService._();

  static final _dateFmt = DateFormat('dd/MM/yyyy');
  static final _dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');
  static final _fileStampFmt = DateFormat('yyyyMMdd_HHmm');

  /// Nama file laporan otomatis standar: UbiTrack_Laporan_YYYYMMDD_HHmm.pdf/.xlsx
  static String buildReportFileName(String extension, {DateTime? now}) {
    final ext = extension.startsWith('.') ? extension.substring(1) : extension;
    return 'UbiTrack_Laporan_${_fileStampFmt.format(now ?? DateTime.now())}.$ext';
  }

  /// Mengubah semua karakter khusus/Unicode (titik tengah, dash, bullet, dll.)
  /// menjadi karakter ASCII aman agar font standar PDF tidak pernah menampilkan kotak.
  static String sanitizePdfText(String input) {
    final replaced = input
        .replaceAll('\u2022', ' - ') // •
        .replaceAll('\u2023', ' - ') // ‣
        .replaceAll('\u25AA', ' - ') // ▪
        .replaceAll('\u25CF', ' - ') // ●
        .replaceAll('\u2013', ' - ') // –
        .replaceAll('\u2014', ' - ') // —
        .replaceAll('\u00B1', '+/-') // ±
        .replaceAll('\u00B2', '2') // ²
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u00A0', ' ');

    final sb = StringBuffer();
    for (final rune in replaced.runes) {
      if (rune == 10 || rune == 13 || (rune >= 32 && rune <= 126)) {
        sb.writeCharCode(rune);
      } else {
        sb.write(' ');
      }
    }
    return sb.toString().replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  static Map<String, double> groupExpensesStandard(
    List<FarmTransaction> transactions,
  ) {
    final grouped = <String, double>{
      'Bibit': 0,
      'Pupuk': 0,
      'Tenaga Kerja': 0,
      'Transportasi': 0,
      'Lainnya': 0,
    };
    for (final tx in transactions) {
      if (tx.isIncome) continue;
      final cat = tx.category.toLowerCase();
      if (cat.contains('bibit') || cat.contains('stek')) {
        grouped['Bibit'] = (grouped['Bibit'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('pupuk') || cat.contains('dolomit')) {
        grouped['Pupuk'] = (grouped['Pupuk'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('tenaga') || cat.contains('olah')) {
        grouped['Tenaga Kerja'] = (grouped['Tenaga Kerja'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('transport') || cat.contains('panen')) {
        grouped['Transportasi'] = (grouped['Transportasi'] ?? 0) + tx.amountIdr;
      } else {
        grouped['Lainnya'] = (grouped['Lainnya'] ?? 0) + tx.amountIdr;
      }
    }
    return grouped;
  }

  static ({int maxWidth, int quality}) _resolvePhotoQuality(String quality) {
    if (quality.toLowerCase() == 'standar') {
      return (maxWidth: 720, quality: 78);
    }
    return (maxWidth: 480, quality: 58);
  }

  // ---------------------------------------------------------------------------
  // 1. PDF LAPORAN UNTUNG-RUGI PER SIKLUS (UNTUK BAGIKAN KE WHATSAPP)
  // ---------------------------------------------------------------------------
  static Future<Uint8List> generateCycleFinancePdf({
    required FarmerProfile farmer,
    required Plot plot,
    required PlantingCycle cycle,
    required List<FarmTransaction> transactions,
    List<PlantingBed> beds = const [],
    bool includePhotos = true,
    String photoQuality = 'hemat',
  }) async {
    final doc = pw.Document();
    final printedAt = _dateTimeFmt.format(DateTime.now());
    final summary = ReportService.summarize(transactions);
    final isProfit = summary.netProfit >= 0;
    final stdExpenses = groupExpensesStandard(transactions);
    final photoSpec = _resolvePhotoQuality(photoQuality);

    final estMinTon = 10.0 * plot.areaHa;
    final estMaxTon = 15.0 * plot.areaHa;
    final realHarvestKg = summary.totalHarvestKg > 0
        ? summary.totalHarvestKg
        : beds.fold<double>(0, (s, b) => s + b.harvestKg);
    final realTon = realHarvestKg / 1000.0;
    final pctMin = estMinTon > 0 ? (realTon / estMinTon * 100) : 0.0;

    final txPhotoCards = <_PdfPhotoCard>[];
    if (includePhotos) {
      for (final tx in transactions) {
        final txTitle = tx.isIncome && tx.salesChannel.isNotEmpty
            ? tx.salesChannel
            : tx.category;
        for (final att in tx.photos) {
          final memImg = await _loadCompressedPdfImage(
            att.path,
            maxWidth: photoSpec.maxWidth,
            quality: photoSpec.quality,
          );
          if (memImg == null) continue;
          final cap = att.caption.trim().isNotEmpty
              ? att.caption.trim()
              : ReportService.formatRupiah(tx.amountIdr);
          txPhotoCards.add(
            _PdfPhotoCard(
              title: sanitizePdfText(
                '$txTitle (${tx.isIncome ? 'Masuk' : 'Biaya'})',
              ),
              subtitle: sanitizePdfText('$cap | ${_dateFmt.format(att.takenAt)}'),
              image: memImg,
            ),
          );
        }
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 36),
        footer: (ctx) => _pdfFooter(ctx, printedAt),
        build: (context) => [
          _pdfHeader(
            'LAPORAN UNTUNG-RUGI SINGKONG',
            'UbiTrack v${AppConfig.appVersion} | Dicetak: $printedAt',
          ),
          pw.SizedBox(height: 12),
          _infoGrid([
            ['Petani', farmer.name],
            [
              'Kelompok Tani',
              farmer.farmerGroup.isEmpty ? '-' : farmer.farmerGroup,
            ],
            ['Lokasi', farmer.village.isEmpty ? '-' : farmer.village],
            ['Petak Kebun', '${plot.name} (${plot.areaHa} ha)'],
            ['Siklus Tanam', '${cycle.name} (${cycle.status.toUpperCase()})'],
            [
              'Varietas & Tanam',
              '${AppConfig.cleanVarietyName(cycle.variety)} | ${_dateFmt.format(cycle.plantingDate)}',
            ],
          ]),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F1F8E9'),
              border: pw.Border.all(color: PdfColor.fromHex('#81C784')),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RINGKASAN KEUANGAN SIKLUS',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11.5,
                    color: PdfColor.fromHex('#1B5E20'),
                  ),
                ),
                pw.SizedBox(height: 6),
                _summaryRow(
                  'Total Modal / Biaya',
                  ReportService.formatRupiah(summary.totalExpense),
                ),
                _summaryRow(
                  'Total Pemasukan',
                  ReportService.formatRupiah(summary.totalIncome),
                ),
                pw.Divider(),
                _summaryRow(
                  isProfit ? 'UNTUNG BERSIH' : 'RUGI BERSIH',
                  ReportService.formatRupiah(summary.netProfit),
                  bold: true,
                ),
                pw.SizedBox(height: 4),
                _summaryRow(
                  'Estimasi Panen (Konservatif 10-15 ton/ha)',
                  '${estMinTon.toStringAsFixed(1)} - ${estMaxTon.toStringAsFixed(1)} ton',
                ),
                _summaryRow(
                  'Realisasi Panen Tercatat',
                  '${realHarvestKg.toStringAsFixed(0)} kg (${realTon.toStringAsFixed(2)} ton | ${pctMin.toStringAsFixed(0)}% target min)',
                ),
                if (summary.totalHarvestKg > 0)
                  _summaryRow(
                    'Biaya Produksi per kg',
                    '${ReportService.formatRupiah(summary.costPerKg)}/kg',
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          _sectionTitle('Rekap Biaya per Kategori'),
          _styledTable(
            headers: const ['Kelompok Biaya', 'Total (Rp)', 'Porsi'],
            data: stdExpenses.entries.map((e) {
              final pct = summary.totalExpense > 0
                  ? (e.value / summary.totalExpense * 100).round()
                  : 0;
              return [
                e.key,
                ReportService.formatRupiah(e.value),
                '$pct%',
              ];
            }).toList(),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FixedColumnWidth(55),
            },
          ),
          if (summary.expenseByCategory.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            ..._buildExpenseChartWidgets(summary),
          ],
          pw.SizedBox(height: 12),
          _sectionTitle('Daftar Transaksi (${transactions.length})'),
          if (transactions.isEmpty)
            pw.Text(
              'Belum ada transaksi tercatat pada siklus ini.',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
            )
          else
            _styledTable(
              fontSize: 8,
              headers: const [
                'Tanggal',
                'Tipe',
                'Kategori / Saluran',
                'Berat (kg)',
                'Nominal',
                'Foto',
                'Catatan',
              ],
              data: transactions
                  .map(
                    (tx) => [
                      _dateFmt.format(tx.txDate),
                      tx.isIncome ? 'Pemasukan' : 'Biaya',
                      tx.isIncome && tx.salesChannel.isNotEmpty
                          ? tx.salesChannel
                          : tx.category,
                      tx.weightKg > 0 ? tx.weightKg.toStringAsFixed(0) : '-',
                      ReportService.formatRupiah(tx.amountIdr),
                      tx.photos.isNotEmpty ? '${tx.photos.length}' : '-',
                      tx.buyerName.isNotEmpty
                          ? 'Pembeli: ${tx.buyerName}${tx.note.isNotEmpty ? ' | ${tx.note}' : ''}'
                          : (tx.note.isEmpty ? '-' : tx.note),
                    ],
                  )
                  .toList(),
            ),
          if (beds.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _sectionTitle('Status Bedengan Siklus Ini (${beds.length})'),
            _styledTable(
              fontSize: 8,
              headers: const [
                'Bedengan',
                'Pokok',
                'Bibit',
                'Pupuk',
                'Status',
                'Panen (kg)',
              ],
              data: beds
                  .map(
                    (b) => [
                      b.bedName,
                      b.plantCount.toString(),
                      b.seedVariety,
                      b.fertilizerType.split('(').first.trim(),
                      b.isHarvested ? 'Sudah Panen' : 'Belum Panen',
                      b.isHarvested ? b.harvestKg.toStringAsFixed(1) : '-',
                    ],
                  )
                  .toList(),
            ),
            if (beds.where((b) => b.isHarvested).length >= 2) ...[
              pw.SizedBox(height: 10),
              ..._buildBedComparisonChartWidgets(
                beds,
                heading: 'Grafik Perbandingan Bedengan Siklus Ini',
              ),
            ],
          ],
        ],
      ),
    );

    if (txPhotoCards.isNotEmpty) {
      _addPhotoPagesToDocument(
        doc: doc,
        printedAt: printedAt,
        sectionTitle:
            'Lampiran Dokumentasi Nota & Keuangan (${txPhotoCards.length} foto)',
        cards: txPhotoCards,
      );
    }

    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 2. PDF LAPORAN AKHIR MENYELURUH (UNTUK HALAMAN PROFIL)
  // ---------------------------------------------------------------------------
  static Future<Uint8List> generateFullReportPdf({
    required FarmerProfile farmer,
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
    required List<FarmTransaction> transactions,
    required List<InventoryItem> inventoryItems,
    required List<SeedStock> seedStocks,
    required List<PestLog> pestLogs,
    List<PlantingBed> beds = const [],
    List<ActivityLogEntry> activityLogs = const [],
    List<ScheduleTask> tasks = const [],
    bool includePhotos = true,
    String photoQuality = 'hemat',
    ReportOptions? options,
  }) async {
    final result = await generateFullReportPdfWithResult(
      farmer: farmer,
      plots: plots,
      cycles: cycles,
      transactions: transactions,
      inventoryItems: inventoryItems,
      seedStocks: seedStocks,
      pestLogs: pestLogs,
      beds: beds,
      activityLogs: activityLogs,
      tasks: tasks,
      options: options ??
          ReportOptions(
            includePhotos: includePhotos,
            photoQuality: photoQuality,
          ),
    );
    return result.bytes;
  }

  static Future<PdfReportBuildResult> generateFullReportPdfWithResult({
    required FarmerProfile farmer,
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
    required List<FarmTransaction> transactions,
    required List<InventoryItem> inventoryItems,
    required List<SeedStock> seedStocks,
    required List<PestLog> pestLogs,
    List<PlantingBed> beds = const [],
    List<ActivityLogEntry> activityLogs = const [],
    List<ScheduleTask> tasks = const [],
    ReportOptions options = const ReportOptions(),
  }) async {
    final doc = pw.Document();
    final printedAt = _dateTimeFmt.format(DateTime.now());
    final pageFormat = options.pageFormat;

    // Terapkan filter rentang tanggal pada data bertanggal
    final filteredTx =
        transactions.where((t) => options.matchesDate(t.txDate)).toList();
    final filteredLogs =
        pestLogs.where((l) => options.matchesDate(l.observedAt)).toList();
    final filteredActivities =
        activityLogs.where((a) => options.matchesDate(a.timestamp)).toList();
    final filteredBeds =
        beds.where((b) => options.matchesDate(b.plantedDate)).toList();

    final financeSummary = ReportService.summarize(filteredTx);
    final stdExpenses = groupExpensesStandard(filteredTx);
    final taskSummary = ProgressAnalyticsService.computeTaskProgress(tasks);
    final totalPlotsHa = plots.fold<double>(0, (sum, p) => sum + p.areaHa);
    final totalInventoryVal =
        inventoryItems.fold<double>(0, (sum, item) => sum + item.totalPriceIdr);
    final totalInventoryQty =
        inventoryItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final totalSeedVal =
        seedStocks.fold<double>(0, (sum, s) => sum + s.totalPriceIdr);
    final totalSeedQty =
        seedStocks.fold<int>(0, (sum, s) => sum + s.quantity);

    final plotMap = {for (final p in plots) p.id: p};
    final cycleMap = {for (final c in cycles) c.id: c};

    final effectiveAreaHa =
        totalPlotsHa > 0 ? totalPlotsHa : farmer.totalLandHa;
    final estMinTon = 10.0 * effectiveAreaHa;
    final estMaxTon = 15.0 * effectiveAreaHa;
    final realTxKg = financeSummary.totalHarvestKg;
    final realBedKg = filteredBeds.fold<double>(0, (s, b) => s + b.harvestKg);
    final realHarvestKg = realTxKg > 0 ? realTxKg : realBedKg;
    final realTon = realHarvestKg / 1000.0;
    final achievementPct = estMinTon > 0 ? (realTon / estMinTon * 100) : 0.0;

    // Hitung perkiraan total foto; turunkan kualitas otomatis jika foto sangat banyak (>20) agar hemat RAM
    final candidatePhotoCount =
        filteredBeds.fold<int>(0, (s, b) => s + b.allPhotos.length) +
            filteredTx.fold<int>(0, (s, t) => s + t.photos.length) +
            inventoryItems.fold<int>(0, (s, i) => s + i.allPhotos.length) +
            filteredLogs.fold<int>(0, (s, l) => s + l.allPhotos.length);
    final autoDowngraded = options.includePhotos &&
        options.photoQuality.toLowerCase() == 'standar' &&
        candidatePhotoCount > 20;
    final effectivePhotoQuality =
        autoDowngraded ? 'hemat' : options.photoQuality;
    final photoSpec = _resolvePhotoQuality(effectivePhotoQuality);

    final profileImg =
        (options.includePhotos && options.includeProfile && farmer.photoPath != null)
            ? await _loadCompressedPdfImage(
                farmer.photoPath!,
                maxWidth: 320,
                quality: photoSpec.quality,
              )
            : null;

    final bedPhotoCards = <_PdfPhotoCard>[];
    final txPhotoCards = <_PdfPhotoCard>[];
    final invPhotoCards = <_PdfPhotoCard>[];
    final pestPhotoCards = <_PdfPhotoCard>[];

    if (options.includePhotos) {
      if (options.includeBeds) {
        for (final b in filteredBeds) {
          for (final att in b.allPhotos) {
            final memImg = await _loadCompressedPdfImage(
              att.path,
              maxWidth: photoSpec.maxWidth,
              quality: photoSpec.quality,
            );
            if (memImg == null) continue;
            final cap = att.caption.trim().isNotEmpty
                ? att.caption.trim()
                : '${b.seedVariety} - ${b.fertilizerType.split('(').first.trim()}';
            bedPhotoCards.add(
              _PdfPhotoCard(
                title: sanitizePdfText('${b.bedName} (${b.plantCount} pkk)'),
                subtitle:
                    sanitizePdfText('$cap | ${_dateFmt.format(att.takenAt)}'),
                image: memImg,
              ),
            );
          }
        }
      }

      if (options.includeTransactions) {
        for (final tx in filteredTx) {
          final txTitle = tx.isIncome && tx.salesChannel.isNotEmpty
              ? tx.salesChannel
              : tx.category;
          for (final att in tx.photos) {
            final memImg = await _loadCompressedPdfImage(
              att.path,
              maxWidth: photoSpec.maxWidth,
              quality: photoSpec.quality,
            );
            if (memImg == null) continue;
            final cap = att.caption.trim().isNotEmpty
                ? att.caption.trim()
                : ReportService.formatRupiah(tx.amountIdr);
            txPhotoCards.add(
              _PdfPhotoCard(
                title: sanitizePdfText(
                  '$txTitle (${tx.isIncome ? 'Masuk' : 'Biaya'})',
                ),
                subtitle:
                    sanitizePdfText('$cap | ${_dateFmt.format(att.takenAt)}'),
                image: memImg,
              ),
            );
          }
        }
      }

      if (options.includeInventory) {
        for (final item in inventoryItems) {
          for (final att in item.allPhotos) {
            final memImg = await _loadCompressedPdfImage(
              att.path,
              maxWidth: photoSpec.maxWidth,
              quality: photoSpec.quality,
            );
            if (memImg == null) continue;
            final cap = att.caption.trim().isNotEmpty
                ? att.caption.trim()
                : '${item.quantity} unit - ${item.condition}';
            invPhotoCards.add(
              _PdfPhotoCard(
                title: sanitizePdfText(item.name),
                subtitle:
                    sanitizePdfText('$cap | ${_dateFmt.format(att.takenAt)}'),
                image: memImg,
              ),
            );
          }
        }
      }

      if (options.includePestLogs) {
        for (final log in filteredLogs) {
          for (final att in log.allPhotos) {
            final memImg = await _loadCompressedPdfImage(
              att.path,
              maxWidth: photoSpec.maxWidth,
              quality: photoSpec.quality,
            );
            if (memImg == null) continue;
            final labelTag = log.manualLabel.isNotEmpty
                ? 'Label: ${log.manualLabel}'
                : 'Pengamatan kebun';
            final cap = att.caption.trim().isNotEmpty
                ? att.caption.trim()
                : labelTag;
            pestPhotoCards.add(
              _PdfPhotoCard(
                title: sanitizePdfText(log.suspectedPest),
                subtitle:
                    sanitizePdfText('$cap | ${_dateFmt.format(att.takenAt)}'),
                image: memImg,
              ),
            );
          }
        }
      }
    }

    final totalEmbeddedPhotos = (profileImg != null ? 1 : 0) +
        bedPhotoCards.length +
        txPhotoCards.length +
        invPhotoCards.length +
        pestPhotoCards.length;

    final bodyWidgets = <pw.Widget>[
      _pdfHeader(
        'LAPORAN AKHIR MENYELURUH UBITRACK',
        'Rekap Kebun, Keuangan, Bedengan & Dokumentasi | UbiTrack v${AppConfig.appVersion} | Kertas ${options.paperSize} | $printedAt',
      ),
    ];

    if (options.includeProfile) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('1. Profil Petani & Lahan'),
        if (profileImg != null)
          pw.Table(
            columnWidths: const {
              0: pw.FixedColumnWidth(84),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              pw.TableRow(
                verticalAlignment: pw.TableCellVerticalAlignment.top,
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(right: 10),
                    child: pw.Container(
                      width: 72,
                      height: 72,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(
                          color: PdfColor.fromHex('#2E7D32'),
                          width: 1.5,
                        ),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.ClipRRect(
                        horizontalRadius: 7,
                        verticalRadius: 7,
                        child: pw.Image(
                          profileImg,
                          width: 72,
                          height: 72,
                          fit: pw.BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  _infoGrid([
                    ['Nama Petani', farmer.name],
                    ['Username', farmer.username],
                    [
                      'Kelompok Tani',
                      farmer.farmerGroup.isEmpty ? '-' : farmer.farmerGroup,
                    ],
                    [
                      'Desa / Wilayah',
                      farmer.village.isEmpty ? '-' : farmer.village,
                    ],
                    [
                      'Luas Tanah (Profil)',
                      '${farmer.totalLandHa.toStringAsFixed(2)} ha',
                    ],
                    [
                      'Total Luas Petak',
                      '${totalPlotsHa.toStringAsFixed(2)} ha (${plots.length} petak, ${cycles.length} siklus)',
                    ],
                  ]),
                ],
              ),
            ],
          )
        else
          _infoGrid([
            ['Nama Petani', farmer.name],
            ['Username', farmer.username],
            [
              'Kelompok Tani',
              farmer.farmerGroup.isEmpty ? '-' : farmer.farmerGroup,
            ],
            [
              'Desa / Wilayah',
              farmer.village.isEmpty ? '-' : farmer.village,
            ],
            [
              'Luas Tanah (Profil)',
              '${farmer.totalLandHa.toStringAsFixed(2)} ha',
            ],
            [
              'Total Luas Petak',
              '${totalPlotsHa.toStringAsFixed(2)} ha (${plots.length} petak, ${cycles.length} siklus)',
            ],
          ]),
      ]);
    }

    if (options.includeFinanceSummary) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('2. Ringkasan Keuangan & Estimasi vs Realisasi Panen'),
        _infoGrid([
          [
            'Total Modal / Biaya',
            ReportService.formatRupiah(financeSummary.totalExpense),
          ],
          [
            'Total Pemasukan',
            ReportService.formatRupiah(financeSummary.totalIncome),
          ],
          [
            financeSummary.netProfit >= 0
                ? 'Total Untung Bersih'
                : 'Total Rugi Bersih',
            ReportService.formatRupiah(financeSummary.netProfit),
          ],
          [
            'Estimasi Panen (Konservatif 10-15 ton/ha)',
            '${estMinTon.toStringAsFixed(1)} - ${estMaxTon.toStringAsFixed(1)} ton (luas ${effectiveAreaHa.toStringAsFixed(2)} ha)',
          ],
          [
            'Realisasi Panen Tercatat',
            '${realHarvestKg.toStringAsFixed(0)} kg (${realTon.toStringAsFixed(2)} ton | ${achievementPct.toStringAsFixed(0)}% dari batas bawah estimasi)',
          ],
          [
            'Total Nilai Inventaris',
            '${ReportService.formatRupiah(totalInventoryVal)} ($totalInventoryQty unit)',
          ],
          [
            'Total Nilai Stok Bibit',
            '${ReportService.formatRupiah(totalSeedVal)} ($totalSeedQty stek)',
          ],
          ['Catatan Hama & Penyakit', '${filteredLogs.length} catatan'],
          [
            'Dokumentasi Foto Terlampir',
            options.includePhotos
                ? '$totalEmbeddedPhotos foto (kualitas: ${effectivePhotoQuality.toUpperCase()})'
                : 'Tidak disertakan (opsi tanpa foto)',
          ],
        ]),
        pw.SizedBox(height: 10),
        // Diagram Lingkaran Progres Kegiatan & Biaya (terbaca pada cetak hitam putih)
        ..._buildSummaryDonutChartsPdf(
          taskSummary: taskSummary,
          stdExpenses: stdExpenses,
          totalExpense: financeSummary.totalExpense,
        ),
        pw.SizedBox(height: 10),
        ..._buildLifecycle7StagePdf(
          plots: plots,
          cycles: cycles,
          tasks: tasks,
          beds: filteredBeds,
          transactions: filteredTx,
          pestLogs: filteredLogs,
          seedStocks: seedStocks,
        ),
        pw.SizedBox(height: 10),
        _sectionTitle('Rekap Biaya per Kategori'),
        _styledTable(
          headers: const ['Kelompok Biaya', 'Total (Rp)', 'Porsi'],
          data: stdExpenses.entries.map((e) {
            final pct = financeSummary.totalExpense > 0
                ? (e.value / financeSummary.totalExpense * 100).round()
                : 0;
            return [
              e.key,
              ReportService.formatRupiah(e.value),
              '$pct%',
            ];
          }).toList(),
          columnWidths: const {
            0: pw.FlexColumnWidth(2.4),
            1: pw.FlexColumnWidth(1.6),
            2: pw.FixedColumnWidth(55),
          },
        ),
        if (financeSummary.expenseByCategory.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          ..._buildExpenseChartWidgets(
            financeSummary,
            heading: 'Grafik Rincian Biaya Semua Siklus',
          ),
        ],
        if (cycles.isNotEmpty && filteredTx.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          ..._buildCycleComparisonChartWidgets(cycles, filteredTx),
        ],
      ]);
    }

    if (options.includePlotsCycles) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('3. Daftar Petak & Siklus Tanam'),
        if (cycles.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 8.5,
            headers: const [
              'Petak',
              'Luas (ha)',
              'Siklus',
              'Varietas',
              'Tgl Tanam',
              'Status',
            ],
            data: cycles.map((c) {
              final plot = plotMap[c.plotId];
              return [
                plot?.name ?? '-',
                (plot?.areaHa ?? 0).toStringAsFixed(2),
                c.name,
                AppConfig.cleanVarietyName(c.variety),
                _dateFmt.format(c.plantingDate),
                c.status.toUpperCase(),
              ];
            }).toList(),
          ),
      ]);
    }

    if (options.includeInventory) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('4. Inventaris Barang'),
        if (inventoryItems.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 8.5,
            headers: const [
              'Nama Barang',
              'Kondisi',
              'Jml',
              'Harga Satuan',
              'Subtotal',
              'Catatan',
            ],
            data: [
              ...inventoryItems.map(
                (item) => [
                  item.name,
                  item.condition,
                  item.quantity.toString(),
                  ReportService.formatRupiah(item.priceIdr),
                  ReportService.formatRupiah(item.totalPriceIdr),
                  item.note.isEmpty ? '-' : item.note,
                ],
              ),
              [
                'TOTAL INVENTARIS',
                '',
                totalInventoryQty.toString(),
                '',
                ReportService.formatRupiah(totalInventoryVal),
                '',
              ],
            ],
          ),
      ]);
    }

    if (options.includeSeeds) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('5. Stok Jenis Bibit'),
        if (seedStocks.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 8.5,
            headers: const [
              'Jenis Bibit',
              'Asal Bibit',
              'Kondisi',
              'Jml',
              'Harga',
              'Total Nilai',
            ],
            data: [
              ...seedStocks.map(
                (s) => [
                  s.seedType,
                  s.origin.isEmpty ? '-' : s.origin,
                  s.condition,
                  s.quantity.toString(),
                  ReportService.formatRupiah(s.priceIdr),
                  ReportService.formatRupiah(s.totalPriceIdr),
                ],
              ),
              [
                'TOTAL BIBIT',
                '',
                '',
                totalSeedQty.toString(),
                '',
                ReportService.formatRupiah(totalSeedVal),
              ],
            ],
          ),
      ]);
    }

    if (options.includeTransactions) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('6. Rincian Transaksi Keuangan (${filteredTx.length})'),
        if (filteredTx.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 8,
            headers: const [
              'Tanggal',
              'Siklus',
              'Tipe',
              'Kategori/Saluran',
              'Berat (kg)',
              'Nominal',
              'Foto',
            ],
            data: filteredTx.map((tx) {
              final cycle = cycleMap[tx.cycleId];
              return [
                _dateFmt.format(tx.txDate),
                cycle?.name ?? '-',
                tx.isIncome ? 'Pemasukan' : 'Biaya',
                tx.isIncome && tx.salesChannel.isNotEmpty
                    ? tx.salesChannel
                    : tx.category,
                tx.weightKg > 0 ? tx.weightKg.toStringAsFixed(0) : '-',
                ReportService.formatRupiah(tx.amountIdr),
                tx.photos.isNotEmpty ? '${tx.photos.length}' : '-',
              ];
            }).toList(),
          ),
      ]);
    }

    if (options.includeBeds) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle(
          '7. Uji Coba Bedengan & Status Panen (${filteredBeds.length} bedengan)',
        ),
        if (filteredBeds.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else ...[
          _styledTable(
            fontSize: 7.8,
            headers: const [
              'Bedengan',
              'Pokok',
              'Bibit',
              'Pupuk',
              'Status',
              'Biaya',
              'Panen (kg)',
              'kg/Pkk',
              'Laba Bersih',
            ],
            data: filteredBeds
                .map(
                  (b) => [
                    b.bedName,
                    b.plantCount.toString(),
                    b.seedVariety,
                    b.fertilizerType.split('(').first.trim(),
                    b.isHarvested ? 'Sudah Panen' : 'Belum Panen',
                    ReportService.formatRupiah(b.treatmentCostIdr),
                    b.isHarvested ? b.harvestKg.toStringAsFixed(1) : '-',
                    b.isHarvested ? b.kgPerPlant.toStringAsFixed(2) : '-',
                    b.isHarvested
                        ? ReportService.formatRupiah(b.netProfitIdr)
                        : '-',
                  ],
                )
                .toList(),
          ),
          if (filteredBeds.where((b) => b.isHarvested).length >= 2) ...[
            pw.SizedBox(height: 10),
            ..._buildBedComparisonChartWidgets(
              filteredBeds,
              heading: 'Grafik Perbandingan Hasil & Rekomendasi Bedengan',
            ),
          ],
        ],
      ]);
    }

    if (options.includePestLogs) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle('8. Catatan Hama & Penyakit (${filteredLogs.length})'),
        if (filteredLogs.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 8,
            headers: const [
              'Tanggal',
              'Dugaan Gejala',
              'Label Manual',
              'Bagian',
              'Tindakan',
              'Foto',
            ],
            data: filteredLogs
                .map(
                  (l) => [
                    _dateFmt.format(l.observedAt),
                    l.suspectedPest,
                    l.manualLabel.isEmpty ? '-' : l.manualLabel,
                    l.plantPart.isEmpty ? '-' : l.plantPart,
                    l.actionTaken.isEmpty ? '-' : l.actionTaken,
                    '${l.allPhotos.length}',
                  ],
                )
                .toList(),
          ),
      ]);
    }

    if (options.includeActivityLogs) {
      bodyWidgets.addAll([
        pw.SizedBox(height: 12),
        _sectionTitle(
          '9. Riwayat Aktivitas Terbaru (${filteredActivities.take(40).length} entri)',
        ),
        if (filteredActivities.isEmpty)
          pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 9))
        else
          _styledTable(
            fontSize: 7.5,
            columnWidths: const {
              0: pw.FixedColumnWidth(84),
              1: pw.FixedColumnWidth(68),
              2: pw.FlexColumnWidth(2.1),
              3: pw.FlexColumnWidth(2.5),
            },
            headers: const ['Waktu', 'Kategori', 'Aktivitas', 'Keterangan'],
            data: filteredActivities
                .take(40)
                .map(
                  (a) => [
                    _dateTimeFmt.format(a.timestamp),
                    a.category.toUpperCase(),
                    a.title,
                    a.detail.isEmpty ? '-' : a.detail,
                  ],
                )
                .toList(),
          ),
      ]);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 36),
        footer: (ctx) => _pdfFooter(ctx, printedAt),
        build: (context) => bodyWidgets,
      ),
    );

    if (options.includePhotos) {
      if (bedPhotoCards.isNotEmpty) {
        _addPhotoPagesToDocument(
          doc: doc,
          printedAt: printedAt,
          pageFormat: pageFormat,
          sectionTitle:
              '10A. Dokumentasi Perkembangan Bedengan (${bedPhotoCards.length} foto)',
          cards: bedPhotoCards,
        );
      }
      if (txPhotoCards.isNotEmpty) {
        _addPhotoPagesToDocument(
          doc: doc,
          printedAt: printedAt,
          pageFormat: pageFormat,
          sectionTitle:
              '10B. Dokumentasi Nota & Bukti Keuangan (${txPhotoCards.length} foto)',
          cards: txPhotoCards,
        );
      }
      if (invPhotoCards.isNotEmpty) {
        _addPhotoPagesToDocument(
          doc: doc,
          printedAt: printedAt,
          pageFormat: pageFormat,
          sectionTitle:
              '10C. Dokumentasi Inventaris Barang (${invPhotoCards.length} foto)',
          cards: invPhotoCards,
        );
      }
      if (pestPhotoCards.isNotEmpty) {
        _addPhotoPagesToDocument(
          doc: doc,
          printedAt: printedAt,
          pageFormat: pageFormat,
          sectionTitle:
              '10D. Dokumentasi Pengamatan Hama & Penyakit (${pestPhotoCards.length} foto)',
          cards: pestPhotoCards,
        );
      }
    }

    final savedBytes = await doc.save();
    return PdfReportBuildResult(
      bytes: savedBytes,
      downgradedPhotoQuality: autoDowngraded,
      embeddedPhotoCount: totalEmbeddedPhotos,
    );
  }

  /// Ringkasan sheet & jumlah baris untuk Pratinjau Excel sebelum ekspor.
  static List<ExcelSheetPreviewInfo> buildExcelPreviewSummary({
    required List<FarmTransaction> transactions,
    required List<InventoryItem> inventoryItems,
    required List<SeedStock> seedStocks,
    required List<PlantingBed> beds,
    required List<ActivityLogEntry> activityLogs,
    required List<PestLog> pestLogs,
  }) {
    return [
      const ExcelSheetPreviewInfo(sheetName: 'Ringkasan', rowCount: 23),
      ExcelSheetPreviewInfo(
        sheetName: 'Keuangan',
        rowCount: transactions.length,
      ),
      ExcelSheetPreviewInfo(
        sheetName: 'Inventaris',
        rowCount: inventoryItems.length,
      ),
      ExcelSheetPreviewInfo(
        sheetName: 'Bibit',
        rowCount: seedStocks.length,
      ),
      ExcelSheetPreviewInfo(
        sheetName: 'Bedengan',
        rowCount: beds.length,
      ),
      ExcelSheetPreviewInfo(
        sheetName: 'Aktivitas',
        rowCount: activityLogs.length,
      ),
      ExcelSheetPreviewInfo(
        sheetName: 'Hama',
        rowCount: pestLogs.length,
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // 3. EXCEL (.XLSX) LAPORAN AKHIR MENYELURUH (7 SHEET + FORMAT RUPIAH & HEADER TEBAL)
  // ---------------------------------------------------------------------------
  static Uint8List generateFullReportExcel({
    required FarmerProfile farmer,
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
    required List<FarmTransaction> transactions,
    required List<InventoryItem> inventoryItems,
    required List<SeedStock> seedStocks,
    required List<PestLog> pestLogs,
    List<PlantingBed> beds = const [],
    List<ActivityLogEntry> activityLogs = const [],
  }) {
    final financeSummary = ReportService.summarize(transactions);
    final stdExpenses = groupExpensesStandard(transactions);
    final totalPlotsHa = plots.fold<double>(0, (sum, p) => sum + p.areaHa);
    final totalInventoryVal =
        inventoryItems.fold<double>(0, (sum, item) => sum + item.totalPriceIdr);
    final totalInventoryQty =
        inventoryItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final totalSeedVal =
        seedStocks.fold<double>(0, (sum, s) => sum + s.totalPriceIdr);
    final totalSeedQty =
        seedStocks.fold<int>(0, (sum, s) => sum + s.quantity);

    final cycleMap = {for (final c in cycles) c.id: c};
    final effectiveHa = totalPlotsHa > 0 ? totalPlotsHa : farmer.totalLandHa;

    final sheets = <_XlsxSheetSpec>[
      _XlsxSheetSpec(
        name: 'Ringkasan',
        currencyColumns: const {1},
        rows: [
          ['Keterangan', 'Nilai'],
          ['Aplikasi', 'UbiTrack v${AppConfig.appVersion}'],
          ['Tanggal Cetak', _dateTimeFmt.format(DateTime.now())],
          ['Nama Petani', farmer.name],
          ['Kelompok Tani', farmer.farmerGroup],
          ['Desa / Wilayah', farmer.village],
          ['Luas Tanah Profil (ha)', farmer.totalLandHa],
          ['Total Luas Petak (ha)', totalPlotsHa],
          ['Jumlah Petak / Siklus', '${plots.length} petak / ${cycles.length} siklus'],
          ['Estimasi Panen Konservatif (ton)', '${(10.0 * effectiveHa).toStringAsFixed(1)} - ${(15.0 * effectiveHa).toStringAsFixed(1)} ton'],
          ['Realisasi Panen Tercatat (kg)', financeSummary.totalHarvestKg],
          ['Total Modal / Biaya (Rp)', financeSummary.totalExpense],
          ['Total Pemasukan (Rp)', financeSummary.totalIncome],
          ['Untung / Rugi Bersih (Rp)', financeSummary.netProfit],
          ['Rekap Biaya - Bibit (Rp)', stdExpenses['Bibit'] ?? 0],
          ['Rekap Biaya - Pupuk (Rp)', stdExpenses['Pupuk'] ?? 0],
          ['Rekap Biaya - Tenaga Kerja (Rp)', stdExpenses['Tenaga Kerja'] ?? 0],
          ['Rekap Biaya - Transportasi (Rp)', stdExpenses['Transportasi'] ?? 0],
          ['Rekap Biaya - Lainnya (Rp)', stdExpenses['Lainnya'] ?? 0],
          ['Total Harga Inventaris (Rp)', totalInventoryVal],
          ['Total Nilai Stok Bibit (Rp)', totalSeedVal],
          ['Jumlah Bedengan', beds.length],
          ['Jumlah Catatan Hama', pestLogs.length],
          ['Jumlah Aktivitas', activityLogs.length],
        ],
      ),
      _XlsxSheetSpec(
        name: 'Keuangan',
        currencyColumns: const {7},
        rows: [
          [
            'Tanggal',
            'Siklus',
            'Tipe',
            'Kategori',
            'Saluran Jual',
            'Pembeli',
            'Berat (kg)',
            'Nominal (Rp)',
            'Jml Foto',
            'Catatan',
          ],
          ...transactions.map(
            (tx) => [
              _dateFmt.format(tx.txDate),
              cycleMap[tx.cycleId]?.name ?? '-',
              tx.isIncome ? 'Pemasukan' : 'Biaya',
              tx.category,
              tx.salesChannel,
              tx.buyerName,
              tx.weightKg,
              tx.amountIdr,
              tx.photos.length,
              tx.note,
            ],
          ),
        ],
      ),
      _XlsxSheetSpec(
        name: 'Inventaris',
        currencyColumns: const {3, 4},
        rows: [
          [
            'Nama Barang',
            'Kondisi',
            'Jumlah',
            'Harga Satuan (Rp)',
            'Subtotal (Rp)',
            'Jml Foto',
            'Catatan',
          ],
          ...inventoryItems.map(
            (item) => [
              item.name,
              item.condition,
              item.quantity,
              item.priceIdr,
              item.totalPriceIdr,
              item.allPhotos.length,
              item.note,
            ],
          ),
          [
            'TOTAL HARGA INVENTARIS',
            '',
            totalInventoryQty,
            '',
            totalInventoryVal,
            '',
            '',
          ],
        ],
      ),
      _XlsxSheetSpec(
        name: 'Bibit',
        currencyColumns: const {3, 4},
        rows: [
          [
            'Jenis Bibit',
            'Jumlah Bibit',
            'Asal Bibit',
            'Harga Satuan (Rp)',
            'Total Nilai (Rp)',
            'Kondisi Bibit',
          ],
          ...seedStocks.map(
            (s) => [
              s.seedType,
              s.quantity,
              s.origin,
              s.priceIdr,
              s.totalPriceIdr,
              s.condition,
            ],
          ),
          ['TOTAL BIBIT', totalSeedQty, '', '', totalSeedVal, ''],
        ],
      ),
      _XlsxSheetSpec(
        name: 'Bedengan',
        currencyColumns: const {7, 10, 11},
        rows: [
          [
            'Periode',
            'Bedengan',
            'Status',
            'Jml Pokok',
            'Bibit',
            'Perlakuan Pupuk',
            'Detail Pupuk',
            'Biaya Perlakuan (Rp)',
            'Panen (kg)',
            'kg/Pokok',
            'Biaya/kg (Rp)',
            'Laba Bersih (Rp)',
            'Jml Foto',
            'Kualitas',
          ],
          ...beds.map(
            (b) => [
              cycleMap[b.cycleId]?.name ?? '-',
              b.bedName,
              b.isHarvested ? 'Sudah Panen' : 'Belum Panen',
              b.plantCount,
              b.seedVariety,
              b.fertilizerType,
              b.fertilizerDetail,
              b.treatmentCostIdr,
              b.harvestKg,
              b.isHarvested ? double.parse(b.kgPerPlant.toStringAsFixed(2)) : 0,
              b.isHarvested ? b.costPerKg.round() : 0,
              b.isHarvested ? b.netProfitIdr.round() : 0,
              b.allPhotos.length,
              b.qualityNote,
            ],
          ),
        ],
      ),
      _XlsxSheetSpec(
        name: 'Aktivitas',
        currencyColumns: const {},
        rows: [
          ['Waktu', 'Kategori', 'Aksi', 'Aktivitas', 'Keterangan'],
          ...activityLogs.map(
            (a) => [
              _dateTimeFmt.format(a.timestamp),
              a.category.toUpperCase(),
              a.action,
              a.title,
              a.detail,
            ],
          ),
        ],
      ),
      _XlsxSheetSpec(
        name: 'Hama',
        currencyColumns: const {},
        rows: [
          [
            'Tanggal',
            'Siklus',
            'Dugaan Gejala',
            'Label Manual',
            'Bagian Tanaman',
            'Umur (HST)',
            'Cuaca',
            'Umur Gejala (hr)',
            'Tindakan',
            'Jml Foto',
            'Catatan',
          ],
          ...pestLogs.map(
            (l) => [
              _dateFmt.format(l.observedAt),
              cycleMap[l.cycleId]?.name ?? '-',
              l.suspectedPest,
              l.manualLabel.isEmpty ? '-' : l.manualLabel,
              l.plantPart,
              l.plantAgeDays,
              l.weather,
              l.symptomAgeDays,
              l.actionTaken,
              l.allPhotos.length,
              l.note,
            ],
          ),
        ],
      ),
    ];

    return _buildXlsxBytes(sheets);
  }

  // ---------------------------------------------------------------------------
  // PDF IMAGE COMPRESSION & VISUAL CHART / PHOTO GRID HELPERS
  // ---------------------------------------------------------------------------
  static Future<pw.MemoryImage?> _loadCompressedPdfImage(
    String path, {
    int maxWidth = 480,
    int quality = 60,
  }) async {
    if (kIsWeb || path.trim().isEmpty) return null;
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final rawBytes = await file.readAsBytes();
      if (rawBytes.isEmpty) return null;
      try {
        final decoded = img.decodeImage(rawBytes);
        if (decoded != null) {
          final resized = decoded.width > maxWidth
              ? img.copyResize(decoded, width: maxWidth)
              : decoded;
          final jpgBytes = img.encodeJpg(resized, quality: quality);
          return pw.MemoryImage(Uint8List.fromList(jpgBytes));
        }
      } catch (_) {
        // Fallback ke bytes asli
      }
      return pw.MemoryImage(rawBytes);
    } catch (_) {
      return null;
    }
  }

  static List<pw.Widget> _buildExpenseChartWidgets(
    ProfitLossSummary summary, {
    String heading = 'Grafik Porsi Biaya per Kategori',
  }) {
    final entries = summary.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return const [];
    final total = summary.totalExpense <= 0 ? 1.0 : summary.totalExpense;
    return [
      _sectionTitle(heading),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          children: entries.map((e) {
            final ratio = (e.value / total).clamp(0.0, 1.0);
            final pct = (ratio * 100).round();
            return _pdfBarRow(
              label: e.key,
              ratio: ratio,
              barColor: PdfColor.fromHex('#EF6C00'),
              valueText: '${ReportService.formatRupiah(e.value)} ($pct%)',
            );
          }).toList(),
        ),
      ),
    ];
  }

  static List<pw.Widget> _buildCycleComparisonChartWidgets(
    List<PlantingCycle> cycles,
    List<FarmTransaction> transactions,
  ) {
    final items = cycles.map((c) {
      final txs = transactions.where((t) => t.cycleId == c.id).toList();
      return (cycle: c, summary: ReportService.summarize(txs));
    }).toList();

    double maxVal = 1;
    for (final it in items) {
      maxVal = math.max(maxVal, it.summary.totalExpense);
      maxVal = math.max(maxVal, it.summary.totalIncome);
    }

    return [
      _sectionTitle('Grafik Perbandingan Modal vs Omzet Antar Siklus'),
      ...items.map((it) {
        final expRatio = (it.summary.totalExpense / maxVal).clamp(0.0, 1.0);
        final incRatio = (it.summary.totalIncome / maxVal).clamp(0.0, 1.0);
        final netColor = it.summary.netProfit >= 0
            ? PdfColor.fromHex('#2E7D32')
            : PdfColor.fromHex('#C62828');
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    sanitizePdfText(it.cycle.name),
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    sanitizePdfText(
                      'Laba: ${ReportService.formatRupiah(it.summary.netProfit)}',
                    ),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: netColor,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
              _pdfBarRow(
                label: 'Modal',
                ratio: expRatio,
                barColor: PdfColor.fromHex('#FB8C00'),
                valueText: ReportService.formatRupiah(it.summary.totalExpense),
                labelWidth: 50,
              ),
              _pdfBarRow(
                label: 'Omzet',
                ratio: incRatio,
                barColor: PdfColor.fromHex('#2E7D32'),
                valueText: ReportService.formatRupiah(it.summary.totalIncome),
                labelWidth: 50,
              ),
            ],
          ),
        );
      }),
    ];
  }

  static List<pw.Widget> _buildBedComparisonChartWidgets(
    List<PlantingBed> beds, {
    String heading = 'Grafik Perbandingan Hasil Bedengan',
  }) {
    final report = BedAnalysisService.analyze(beds);
    final harvested = report.harvestedBeds;
    if (harvested.length < 2) return const [];

    double maxKg = 0.1;
    double maxProfit = 1;
    for (final b in harvested) {
      maxKg = math.max(maxKg, b.kgPerPlant);
      maxProfit = math.max(maxProfit, b.netProfitPerPlant.abs());
    }

    return [
      _sectionTitle(heading),
      pw.Container(
        padding: const pw.EdgeInsets.all(8),
        margin: const pw.EdgeInsets.only(bottom: 8),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#F1F8E9'),
          border: pw.Border.all(color: PdfColor.fromHex('#A5D6A7')),
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Text(
          sanitizePdfText('Kesimpulan Kebun: ${report.recommendation}'),
          style: const pw.TextStyle(fontSize: 8.5),
        ),
      ),
      ...harvested.map((b) {
        final kgRatio = (b.kgPerPlant / maxKg).clamp(0.0, 1.0);
        final profitRatio =
            (b.netProfitPerPlant.clamp(0, maxProfit) / maxProfit)
                .clamp(0.0, 1.0);
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                sanitizePdfText(
                  '${b.bedName} - ${b.seedVariety} - ${b.fertilizerType.split('(').first.trim()}',
                ),
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              _pdfBarRow(
                label: 'Bobot',
                ratio: kgRatio,
                barColor: PdfColor.fromHex('#1E88E5'),
                valueText: '${b.kgPerPlant.toStringAsFixed(2)} kg/pkk',
                labelWidth: 50,
              ),
              _pdfBarRow(
                label: 'Laba',
                ratio: profitRatio,
                barColor: b.netProfitPerPlant >= 0
                    ? PdfColor.fromHex('#2E7D32')
                    : PdfColor.fromHex('#C62828'),
                valueText:
                    '${ReportService.formatRupiah(b.netProfitPerPlant)}/pkk',
                labelWidth: 50,
              ),
            ],
          ),
        );
      }),
    ];
  }

  static pw.Widget _pdfBarRow({
    required String label,
    required double ratio,
    required PdfColor barColor,
    required String valueText,
    double labelWidth = 105,
  }) {
    const trackWidth = 210.0;
    final filledWidth =
        (trackWidth * ratio.clamp(0.0, 1.0)).clamp(2.0, trackWidth);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Table(
        columnWidths: {
          0: pw.FixedColumnWidth(labelWidth),
          1: const pw.FixedColumnWidth(trackWidth + 12),
          2: const pw.FlexColumnWidth(1),
        },
        children: [
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.Text(
                sanitizePdfText(label),
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                child: pw.Container(
                  width: trackWidth,
                  height: 8,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Align(
                    alignment: pw.Alignment.centerLeft,
                    child: ratio <= 0
                        ? pw.SizedBox()
                        : pw.Container(
                            width: filledWidth,
                            height: 8,
                            decoration: pw.BoxDecoration(
                              color: barColor,
                              borderRadius: pw.BorderRadius.circular(3),
                            ),
                          ),
                  ),
                ),
              ),
              pw.Text(
                sanitizePdfText(valueText),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _buildLifecycle7StagePdf({
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
    required List<ScheduleTask> tasks,
    required List<PlantingBed> beds,
    required List<FarmTransaction> transactions,
    required List<PestLog> pestLogs,
    required List<SeedStock> seedStocks,
  }) {
    if (cycles.isEmpty) return const [];
    final activeCycle = cycles.firstWhere(
      (c) => c.status == 'aktif',
      orElse: () => cycles.first,
    );
    final activePlot = plots
        .where((p) => p.id == activeCycle.plotId)
        .cast<Plot?>()
        .firstOrNull;
    final cycleTasks =
        tasks.where((t) => t.cycleId == activeCycle.id).toList();
    final cycleBeds =
        beds.where((b) => b.cycleId == activeCycle.id).toList();
    final cycleTxs =
        transactions.where((t) => t.cycleId == activeCycle.id).toList();
    final cyclePests =
        pestLogs.where((l) => l.cycleId == activeCycle.id).toList();

    final lifecycle = ProgressAnalyticsService.computeLifecycleProgress(
      plot: activePlot,
      cycle: activeCycle,
      cycleTasks: cycleTasks,
      cycleBeds: cycleBeds,
      cycleTransactions: cycleTxs,
      cyclePestLogs: cyclePests,
      seedStocks: seedStocks,
    );

    return [
      _sectionTitle(
        'Alur Progres Utuh 7 Tahap (${activeCycle.name} - Total ${lifecycle.totalPercent}%)',
      ),
      _styledTable(
        fontSize: 8.2,
        headers: const ['No', 'Tahap Budidaya', 'Bobot', 'Progres', 'Status'],
        columnWidths: const {
          0: pw.FixedColumnWidth(24),
          1: pw.FlexColumnWidth(2.2),
          2: pw.FixedColumnWidth(40),
          3: pw.FixedColumnWidth(44),
          4: pw.FlexColumnWidth(2.5),
        },
        data: lifecycle.stages
            .map(
              (s) => [
                '${s.stepNumber}',
                s.title,
                '${s.weightPercent}%',
                '${s.percent}%',
                s.detail,
              ],
            )
            .toList(),
      ),
    ];
  }

  static List<pw.Widget> _buildSummaryDonutChartsPdf({
    required TaskProgressSummary taskSummary,
    required Map<String, double> stdExpenses,
    required double totalExpense,
  }) {
    final taskItems = <_PdfDonutItem>[
      if (taskSummary.doneTasks.isNotEmpty)
        _PdfDonutItem(
          code: 'S',
          label: 'Selesai',
          value: taskSummary.doneTasks.length.toDouble(),
          color: PdfColor.fromHex('#2E7D32'),
          detail: '${taskSummary.doneTasks.length} keg.',
        ),
      if (taskSummary.overdueTasks.isNotEmpty)
        _PdfDonutItem(
          code: 'T',
          label: 'Terlambat',
          value: taskSummary.overdueTasks.length.toDouble(),
          color: PdfColor.fromHex('#C62828'),
          detail: '${taskSummary.overdueTasks.length} keg.',
        ),
      if (taskSummary.pendingTasks.isNotEmpty)
        _PdfDonutItem(
          code: 'B',
          label: 'Belum dikerjakan',
          value: taskSummary.pendingTasks.length.toDouble(),
          color: PdfColor.fromHex('#757575'),
          detail: '${taskSummary.pendingTasks.length} keg.',
        ),
      if (taskSummary.cancelledTasks.isNotEmpty)
        _PdfDonutItem(
          code: 'X',
          label: 'Dibatalkan',
          value: taskSummary.cancelledTasks.length.toDouble(),
          color: PdfColor.fromHex('#F9A825'),
          detail: '${taskSummary.cancelledTasks.length} keg.',
        ),
    ];

    final expColors = [
      PdfColor.fromHex('#2E7D32'),
      PdfColor.fromHex('#1565C0'),
      PdfColor.fromHex('#EF6C00'),
      PdfColor.fromHex('#6A1B9A'),
      PdfColor.fromHex('#546E7A'),
    ];
    final expEntries = stdExpenses.entries.where((e) => e.value > 0).toList();
    final expItems = <_PdfDonutItem>[];
    for (var i = 0; i < expEntries.length; i++) {
      final e = expEntries[i];
      expItems.add(
        _PdfDonutItem(
          code: '${i + 1}',
          label: e.key,
          value: e.value,
          color: expColors[i % expColors.length],
          detail: ReportService.formatRupiah(e.value),
        ),
      );
    }

    if (taskItems.isEmpty && expItems.isEmpty) return const [];

    return [
      _sectionTitle('Diagram Progres Kegiatan & Proporsi Biaya'),
      pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(1),
          1: pw.FixedColumnWidth(10),
          2: pw.FlexColumnWidth(1),
        },
        children: [
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.top,
            children: [
              _pdfDonutCard(
                title: 'Progres Kegiatan',
                centerLabel: '${taskSummary.donePercent}%',
                centerSub:
                    '${taskSummary.doneTasks.length}/${taskSummary.totalCount}',
                items: taskItems,
              ),
              pw.SizedBox(width: 10),
              _pdfDonutCard(
                title: 'Biaya per Kategori',
                centerLabel: totalExpense > 0 ? '100%' : '0%',
                centerSub: ReportService.formatRupiah(totalExpense),
                items: expItems,
              ),
            ],
          ),
        ],
      ),
    ];
  }

  static pw.Widget _pdfDonutCard({
    required String title,
    required String centerLabel,
    required String centerSub,
    required List<_PdfDonutItem> items,
  }) {
    final total = items.fold<double>(0, (s, e) => s + e.value);
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.7),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            sanitizePdfText(title),
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (total <= 0)
            pw.Text('Belum ada data.', style: const pw.TextStyle(fontSize: 8))
          else
            pw.Table(
              columnWidths: const {
                0: pw.FixedColumnWidth(72),
                1: pw.FlexColumnWidth(1),
              },
              children: [
                pw.TableRow(
                  verticalAlignment: pw.TableCellVerticalAlignment.middle,
                  children: [
                    pw.Stack(
                      alignment: pw.Alignment.center,
                      children: [
                        pw.CustomPaint(
                          size: const PdfPoint(66, 66),
                          painter: (canvas, size) {
                            final cx = size.x / 2;
                            final cy = size.y / 2;
                            const outerR = 30.0;
                            const innerR = 17.0;
                            var startAngle = math.pi / 2;
                            for (final it in items) {
                              final sweep = (it.value / total) * 2 * math.pi;
                              final steps = math.max(6, (sweep * 14).ceil());
                              canvas.setFillColor(it.color);
                              canvas.moveTo(
                                cx + outerR * math.cos(startAngle),
                                cy + outerR * math.sin(startAngle),
                              );
                              for (var s = 1; s <= steps; s++) {
                                final a = startAngle - (sweep * s / steps);
                                canvas.lineTo(
                                  cx + outerR * math.cos(a),
                                  cy + outerR * math.sin(a),
                                );
                              }
                              for (var s = steps; s >= 0; s--) {
                                final a = startAngle - (sweep * s / steps);
                                canvas.lineTo(
                                  cx + innerR * math.cos(a),
                                  cy + innerR * math.sin(a),
                                );
                              }
                              canvas.closePath();
                              canvas.fillPath();
                              startAngle -= sweep;
                            }
                          },
                        ),
                        pw.Column(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Text(
                              sanitizePdfText(centerLabel),
                              style: pw.TextStyle(
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Text(
                              sanitizePdfText(centerSub),
                              style: const pw.TextStyle(fontSize: 6.2),
                            ),
                          ],
                        ),
                      ],
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 6),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: items.map((it) {
                          final pct = ((it.value / total) * 100).round();
                          return pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 3),
                            child: pw.Text(
                              sanitizePdfText(
                                '[${it.code}] ${it.label}: ${it.detail} ($pct%)',
                              ),
                              style: const pw.TextStyle(fontSize: 7.4),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Menambahkan halaman lampiran foto secara terpisah (maksimal 6 foto / halaman = 2x3).
  static void _addPhotoPagesToDocument({
    required pw.Document doc,
    required String printedAt,
    required String sectionTitle,
    required List<_PdfPhotoCard> cards,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) {
    if (cards.isEmpty) return;
    const perRow = 3;
    const perPage = 6;

    for (var pageStart = 0; pageStart < cards.length; pageStart += perPage) {
      final pageCards =
          cards.sublist(pageStart, math.min(pageStart + perPage, cards.length));
      final pageLabel = cards.length > perPage
          ? '$sectionTitle (Halaman ${(pageStart ~/ perPage) + 1})'
          : sectionTitle;

      final rowTables = <pw.Widget>[];
      for (var i = 0; i < pageCards.length; i += perRow) {
        final slice =
            pageCards.sublist(i, math.min(i + perRow, pageCards.length));
        rowTables.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 10),
            child: pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(1),
                1: pw.FixedColumnWidth(8),
                2: pw.FlexColumnWidth(1),
                3: pw.FixedColumnWidth(8),
                4: pw.FlexColumnWidth(1),
              },
              children: [
                pw.TableRow(
                  verticalAlignment: pw.TableCellVerticalAlignment.top,
                  children: [
                    for (var j = 0; j < perRow; j++) ...[
                      if (j > 0) pw.SizedBox(width: 8),
                      if (j < slice.length)
                        pw.Container(
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(
                              color: PdfColors.grey300,
                              width: 0.7,
                            ),
                            borderRadius: pw.BorderRadius.circular(5),
                          ),
                          child: pw.Column(
                            mainAxisSize: pw.MainAxisSize.min,
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.ClipRRect(
                                horizontalRadius: 4,
                                verticalRadius: 4,
                                child: pw.Image(
                                  slice[j].image,
                                  width: 172,
                                  height: 112,
                                  fit: pw.BoxFit.cover,
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(6),
                                child: pw.Column(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text(
                                      sanitizePdfText(slice[j].title),
                                      maxLines: 2,
                                      style: pw.TextStyle(
                                        fontSize: 8,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                    pw.SizedBox(height: 2),
                                    pw.Text(
                                      sanitizePdfText(slice[j].subtitle),
                                      maxLines: 2,
                                      style: const pw.TextStyle(
                                        fontSize: 7.2,
                                        color: PdfColors.grey700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        pw.SizedBox(),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      }

      doc.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 36),
          footer: (ctx) => _pdfFooter(ctx, printedAt),
          build: (ctx) => [
            _sectionTitle(pageLabel),
            pw.SizedBox(height: 4),
            ...rowTables,
          ],
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // PDF WIDGET HELPERS
  // ---------------------------------------------------------------------------
  static pw.Widget _pdfFooter(pw.Context ctx, String printedAt) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            sanitizePdfText(
              'UbiTrack v${AppConfig.appVersion} | Dicetak: $printedAt',
            ),
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
          ),
          pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  static pw.Widget _styledTable({
    required List<String> headers,
    required List<List<String>> data,
    double fontSize = 8.5,
    Map<int, pw.TableColumnWidth>? columnWidths,
  }) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
        fontSize: fontSize,
      ),
      headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
      cellStyle: pw.TextStyle(fontSize: fontSize),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      columnWidths: columnWidths,
      headers: headers.map(sanitizePdfText).toList(),
      data: data
          .map((row) => row.map(sanitizePdfText).toList())
          .toList(),
    );
  }

  static pw.Widget _pdfHeader(String title, String subtitle) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#2E7D32'),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            sanitizePdfText(title),
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            sanitizePdfText(subtitle),
            style: const pw.TextStyle(color: PdfColors.white, fontSize: 9),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Text(
        sanitizePdfText(title),
        style: pw.TextStyle(
          fontSize: 11.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColor.fromHex('#1B5E20'),
        ),
      ),
    );
  }

  static pw.Widget _infoGrid(List<List<String>> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(3.0),
      },
      children: rows
          .map(
            (r) => pw.TableRow(
              children: [
                pw.Container(
                  color: PdfColors.grey100,
                  padding: const pw.EdgeInsets.all(5.5),
                  child: pw.Text(
                    sanitizePdfText(r[0]),
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 9,
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(5.5),
                  child: pw.Text(
                    sanitizePdfText(r[1]),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  static pw.Widget _summaryRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(2.2),
          1: pw.FlexColumnWidth(1.3),
        },
        children: [
          pw.TableRow(
            children: [
              pw.Text(
                sanitizePdfText(label),
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
              pw.Text(
                sanitizePdfText(value),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PURE-DART STANDARD .XLSX BUILDER (OFFICE OPEN XML + STYLES + AUTO WIDTH)
  // ---------------------------------------------------------------------------
  static Uint8List _buildXlsxBytes(List<_XlsxSheetSpec> sheets) {
    final files = <String, Uint8List>{};

    final sheetOverrides = StringBuffer();
    final workbookSheets = StringBuffer();
    final workbookRels = StringBuffer();

    for (var i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      final safeName = _xmlEscape(sheets[i].name);
      sheetOverrides.writeln(
        '  <Override PartName="/xl/worksheets/sheet$idx.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
      workbookSheets.writeln(
        '    <sheet name="$safeName" sheetId="$idx" r:id="rId$idx"/>',
      );
      workbookRels.writeln(
        '  <Relationship Id="rId$idx" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet$idx.xml"/>',
      );
      files['xl/worksheets/sheet$idx.xml'] =
          Uint8List.fromList(utf8.encode(_buildWorksheetXml(sheets[i])));
    }

    final stylesRelId = 'rId${sheets.length + 1}';
    workbookRels.writeln(
      '  <Relationship Id="$stylesRelId" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/>',
    );

    files['xl/styles.xml'] = Uint8List.fromList(utf8.encode(_buildStylesXml()));

    files['[Content_Types].xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\n'
        '  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\n'
        '  <Default Extension="xml" ContentType="application/xml"/>\n'
        '  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>\n'
        '  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>\n'
        '$sheetOverrides'
        '</Types>\n',
      ),
    );

    files['_rels/.rels'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
        '  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>\n'
        '</Relationships>\n',
      ),
    );

    files['xl/workbook.xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">\n'
        '  <sheets>\n'
        '$workbookSheets'
        '  </sheets>\n'
        '</workbook>\n',
      ),
    );

    files['xl/_rels/workbook.xml.rels'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
        '$workbookRels'
        '</Relationships>\n',
      ),
    );

    return _encodeZipStored(files);
  }

  static String _buildStylesXml() {
    // Style indices:
    // 0 = Normal
    // 1 = Bold header dengan latar hijau muda (#E8F5E9)
    // 2 = Format Rupiah ("Rp "#,##0)
    // 3 = Bold Rupiah (baris TOTAL)
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">\n'
        '  <numFmts count="1">\n'
        '    <numFmt numFmtId="164" formatCode="&quot;Rp &quot;#,##0"/>\n'
        '  </numFmts>\n'
        '  <fonts count="2">\n'
        '    <font><sz val="10"/><name val="Calibri"/></font>\n'
        '    <font><b/><sz val="10"/><name val="Calibri"/></font>\n'
        '  </fonts>\n'
        '  <fills count="3">\n'
        '    <fill><patternFill patternType="none"/></fill>\n'
        '    <fill><patternFill patternType="gray125"/></fill>\n'
        '    <fill><patternFill patternType="solid"><fgColor rgb="FFE8F5E9"/><bgColor indexed="64"/></patternFill></fill>\n'
        '  </fills>\n'
        '  <borders count="1">\n'
        '    <border><left/><right/><top/><bottom/><diagonal/></border>\n'
        '  </borders>\n'
        '  <cellStyleXfs count="1">\n'
        '    <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>\n'
        '  </cellStyleXfs>\n'
        '  <cellXfs count="4">\n'
        '    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>\n'
        '    <xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>\n'
        '    <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>\n'
        '    <xf numFmtId="164" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1" applyNumberFormat="1"/>\n'
        '  </cellXfs>\n'
        '</styleSheet>\n';
  }

  static String _buildWorksheetXml(_XlsxSheetSpec spec) {
    final rows = spec.rows;
    var maxCols = 0;
    for (final row in rows) {
      if (row.length > maxCols) maxCols = row.length;
    }

    // Hitung lebar kolom otomatis dari panjang isi setiap sel
    final colWidths = List<double>.filled(maxCols, 10.0);
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        final v = row[c];
        if (v == null) continue;
        final textLen = v is num
            ? (spec.currencyColumns.contains(c) ? 18 : v.toString().length + 4)
            : v.toString().length + 3;
        final w = textLen.toDouble().clamp(10.0, 44.0);
        if (w > colWidths[c]) colWidths[c] = w;
      }
    }

    final buf = StringBuffer();
    buf.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    buf.writeln(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    );
    if (maxCols > 0) {
      buf.writeln('  <cols>');
      for (var c = 0; c < maxCols; c++) {
        final colNum = c + 1;
        buf.writeln(
          '    <col min="$colNum" max="$colNum" width="${colWidths[c].toStringAsFixed(1)}" customWidth="1"/>',
        );
      }
      buf.writeln('  </cols>');
    }
    buf.writeln('  <sheetData>');
    for (var r = 0; r < rows.length; r++) {
      final rowNum = r + 1;
      final isHeader = r == 0;
      final firstCellText = rows[r].isNotEmpty ? '${rows[r][0] ?? ''}' : '';
      final isTotalRow = firstCellText.startsWith('TOTAL');
      buf.write('    <row r="$rowNum">');
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        final colRef = '${_colLetter(c)}$rowNum';
        final val = row[c];
        if (val == null) continue;
        if (val is num) {
          final isCurrency = spec.currencyColumns.contains(c) &&
              !(spec.name == 'Ringkasan' &&
                  !(firstCellText.contains('(Rp)') ||
                      firstCellText.contains('Modal') ||
                      firstCellText.contains('Pemasukan') ||
                      firstCellText.contains('Untung')));
          final styleId = isHeader
              ? 1
              : (isCurrency ? (isTotalRow ? 3 : 2) : 0);
          buf.write('<c r="$colRef" s="$styleId" t="n"><v>$val</v></c>');
        } else {
          final styleId = (isHeader || isTotalRow) ? 1 : 0;
          final text = _xmlEscape(val.toString());
          buf.write(
            '<c r="$colRef" s="$styleId" t="inlineStr"><is><t>$text</t></is></c>',
          );
        }
      }
      buf.writeln('</row>');
    }
    buf.writeln('  </sheetData>');
    buf.writeln('</worksheet>');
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

  static String _xmlEscape(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static Uint8List _encodeZipStored(Map<String, Uint8List> files) {
    final out = BytesBuilder();
    final centralDir = BytesBuilder();
    var offset = 0;
    var count = 0;

    for (final entry in files.entries) {
      final nameBytes = utf8.encode(entry.key);
      final data = entry.value;
      final crc = _crc32(data);
      final size = data.length;

      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034b50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little);
      localHeader.setUint16(6, 0, Endian.little);
      localHeader.setUint16(8, 0, Endian.little);
      localHeader.setUint16(10, 0, Endian.little);
      localHeader.setUint16(12, 0x5421, Endian.little);
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, size, Endian.little);
      localHeader.setUint32(22, size, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little);

      out.add(localHeader.buffer.asUint8List());
      out.add(nameBytes);
      out.add(data);

      final cdHeader = ByteData(46);
      cdHeader.setUint32(0, 0x02014b50, Endian.little);
      cdHeader.setUint16(4, 20, Endian.little);
      cdHeader.setUint16(6, 20, Endian.little);
      cdHeader.setUint16(8, 0, Endian.little);
      cdHeader.setUint16(10, 0, Endian.little);
      cdHeader.setUint16(12, 0, Endian.little);
      cdHeader.setUint16(14, 0x5421, Endian.little);
      cdHeader.setUint32(16, crc, Endian.little);
      cdHeader.setUint32(20, size, Endian.little);
      cdHeader.setUint32(24, size, Endian.little);
      cdHeader.setUint16(28, nameBytes.length, Endian.little);
      cdHeader.setUint16(30, 0, Endian.little);
      cdHeader.setUint16(32, 0, Endian.little);
      cdHeader.setUint16(34, 0, Endian.little);
      cdHeader.setUint16(36, 0, Endian.little);
      cdHeader.setUint32(38, 0, Endian.little);
      cdHeader.setUint32(42, offset, Endian.little);

      centralDir.add(cdHeader.buffer.asUint8List());
      centralDir.add(nameBytes);

      offset += 30 + nameBytes.length + size;
      count++;
    }

    final cdBytes = centralDir.toBytes();
    out.add(cdBytes);

    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, count, Endian.little);
    eocd.setUint16(10, count, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);
    out.add(eocd.buffer.asUint8List());

    return out.toBytes();
  }

  static int _crc32(Uint8List bytes) {
    var crc = 0xffffffff;
    for (final byte in bytes) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        if ((crc & 1) != 0) {
          crc = (crc >>> 1) ^ 0xedb88320;
        } else {
          crc = crc >>> 1;
        }
      }
    }
    return (~crc) & 0xffffffff;
  }
}

class _XlsxSheetSpec {
  final String name;
  final List<List<Object?>> rows;
  final Set<int> currencyColumns;

  const _XlsxSheetSpec({
    required this.name,
    required this.rows,
    this.currencyColumns = const {},
  });
}
