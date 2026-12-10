import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data' show BytesBuilder;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/models.dart';
import 'bed_analysis_service.dart';
import 'report_service.dart';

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

  // ---------------------------------------------------------------------------
  // 1. PDF LAPORAN UNTUNG-RUGI PER SIKLUS (UNTUK BAGIKAN KE WHATSAPP)
  // ---------------------------------------------------------------------------
  static Future<Uint8List> generateCycleFinancePdf({
    required FarmerProfile farmer,
    required Plot plot,
    required PlantingCycle cycle,
    required List<FarmTransaction> transactions,
    List<PlantingBed> beds = const [],
  }) async {
    final doc = pw.Document();
    final summary = ReportService.summarize(transactions);
    final isProfit = summary.netProfit >= 0;

    final txPhotoCards = <_PdfPhotoCard>[];
    for (final tx in transactions) {
      final txTitle = tx.isIncome && tx.salesChannel.isNotEmpty
          ? tx.salesChannel
          : tx.category;
      for (final att in tx.photos) {
        final memImg = await _loadCompressedPdfImage(att.path);
        if (memImg == null) continue;
        final cap = att.caption.trim().isNotEmpty
            ? att.caption.trim()
            : ReportService.formatRupiah(tx.amountIdr);
        txPhotoCards.add(
          _PdfPhotoCard(
            title: '$txTitle (${tx.isIncome ? 'Masuk' : 'Biaya'})',
            subtitle: '$cap • ${_dateFmt.format(att.takenAt)}',
            image: memImg,
          ),
        );
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        build: (context) => [
          _pdfHeader(
            'LAPORAN UNTUNG-RUGI SINGKONG',
            'Dicetak dari SiKong v1.4.0 pada ${_dateTimeFmt.format(DateTime.now())}',
          ),
          pw.SizedBox(height: 14),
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
              '${cycle.variety} | ${_dateFmt.format(cycle.plantingDate)}',
            ],
          ]),
          pw.SizedBox(height: 14),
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
                    fontSize: 12,
                    color: PdfColor.fromHex('#1B5E20'),
                  ),
                ),
                pw.SizedBox(height: 8),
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
                if (summary.totalHarvestKg > 0) ...[
                  pw.SizedBox(height: 4),
                  _summaryRow(
                    'Total Hasil Panen',
                    '${summary.totalHarvestKg.toStringAsFixed(0)} kg (${(summary.totalHarvestKg / 1000).toStringAsFixed(2)} ton)',
                  ),
                  _summaryRow(
                    'Biaya Produksi per kg',
                    '${ReportService.formatRupiah(summary.costPerKg)}/kg',
                  ),
                ],
              ],
            ),
          ),
          if (summary.expenseByCategory.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            ..._buildExpenseChartWidgets(summary),
          ],
          pw.SizedBox(height: 14),
          _sectionTitle('Daftar Transaksi (${transactions.length})'),
          if (transactions.isEmpty)
            pw.Text(
              'Belum ada transaksi tercatat pada siklus ini.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8.5,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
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
                      tx.note.isEmpty ? '-' : tx.note,
                    ],
                  )
                  .toList(),
            ),
          if (beds.any((b) => b.isHarvested)) ...[
            pw.SizedBox(height: 14),
            ..._buildBedComparisonChartWidgets(
              beds,
              heading: 'Grafik Perbandingan Bedengan Siklus Ini',
            ),
          ],
          if (txPhotoCards.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            ..._buildPhotoGridWidgets(
              sectionTitle:
                  'Lampiran Dokumentasi Nota & Keuangan (${txPhotoCards.length} foto)',
              cards: txPhotoCards,
            ),
          ],
        ],
      ),
    );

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
  }) async {
    final doc = pw.Document();
    final financeSummary = ReportService.summarize(transactions);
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

    // Muat & kompres semua dokumentasi foto secara otomatis (ringan untuk WhatsApp)
    final profileImg = farmer.photoPath != null
        ? await _loadCompressedPdfImage(farmer.photoPath!, maxWidth: 320)
        : null;

    final bedPhotoCards = <_PdfPhotoCard>[];
    for (final b in beds) {
      for (final att in b.allPhotos) {
        final memImg = await _loadCompressedPdfImage(att.path);
        if (memImg == null) continue;
        final cap = att.caption.trim().isNotEmpty
            ? att.caption.trim()
            : '${b.seedVariety} • ${b.fertilizerType.split('(').first.trim()}';
        bedPhotoCards.add(
          _PdfPhotoCard(
            title: '${b.bedName} (${b.plantCount} pkk)',
            subtitle: '$cap • ${_dateFmt.format(att.takenAt)}',
            image: memImg,
          ),
        );
      }
    }

    final txPhotoCards = <_PdfPhotoCard>[];
    for (final tx in transactions) {
      final txTitle = tx.isIncome && tx.salesChannel.isNotEmpty
          ? tx.salesChannel
          : tx.category;
      for (final att in tx.photos) {
        final memImg = await _loadCompressedPdfImage(att.path);
        if (memImg == null) continue;
        final cap = att.caption.trim().isNotEmpty
            ? att.caption.trim()
            : ReportService.formatRupiah(tx.amountIdr);
        txPhotoCards.add(
          _PdfPhotoCard(
            title: '$txTitle (${tx.isIncome ? 'Masuk' : 'Biaya'})',
            subtitle: '$cap • ${_dateFmt.format(att.takenAt)}',
            image: memImg,
          ),
        );
      }
    }

    final invPhotoCards = <_PdfPhotoCard>[];
    for (final item in inventoryItems) {
      for (final att in item.allPhotos) {
        final memImg = await _loadCompressedPdfImage(att.path);
        if (memImg == null) continue;
        final cap = att.caption.trim().isNotEmpty
            ? att.caption.trim()
            : '${item.quantity} unit • ${item.condition}';
        invPhotoCards.add(
          _PdfPhotoCard(
            title: item.name,
            subtitle: '$cap • ${_dateFmt.format(att.takenAt)}',
            image: memImg,
          ),
        );
      }
    }

    final pestPhotoCards = <_PdfPhotoCard>[];
    for (final log in pestLogs) {
      for (final att in log.allPhotos) {
        final memImg = await _loadCompressedPdfImage(att.path);
        if (memImg == null) continue;
        final cap = att.caption.trim().isNotEmpty
            ? att.caption.trim()
            : 'Label AI: ${log.aiLabel}';
        pestPhotoCards.add(
          _PdfPhotoCard(
            title: log.suspectedPest,
            subtitle: '$cap • ${_dateFmt.format(att.takenAt)}',
            image: memImg,
          ),
        );
      }
    }

    final totalEmbeddedPhotos = (profileImg != null ? 1 : 0) +
        bedPhotoCards.length +
        txPhotoCards.length +
        invPhotoCards.length +
        pestPhotoCards.length;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        build: (context) => [
          _pdfHeader(
            'LAPORAN AKHIR MENYELURUH SIKONG',
            'Rekap Kebun, Keuangan, Grafik, Bedengan & Dokumentasi Foto | SiKong v1.4.0 | ${_dateTimeFmt.format(DateTime.now())}',
          ),
          pw.SizedBox(height: 14),
          _sectionTitle('1. Profil Petani & Lahan'),
          if (profileImg != null)
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 74,
                  height: 74,
                  margin: const pw.EdgeInsets.only(right: 10),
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
                    child: pw.Image(profileImg, fit: pw.BoxFit.cover),
                  ),
                ),
                pw.Expanded(
                  child: _infoGrid([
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
          pw.SizedBox(height: 14),
          _sectionTitle('2. Ringkasan Keuangan & Dokumentasi'),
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
              'Total Panen',
              '${financeSummary.totalHarvestKg.toStringAsFixed(0)} kg (${(financeSummary.totalHarvestKg / 1000).toStringAsFixed(2)} ton)',
            ],
            [
              'Total Nilai Inventaris',
              '${ReportService.formatRupiah(totalInventoryVal)} ($totalInventoryQty unit)',
            ],
            [
              'Total Nilai Stok Bibit',
              '${ReportService.formatRupiah(totalSeedVal)} ($totalSeedQty bibit)',
            ],
            ['Catatan Hama / Foto AI', '${pestLogs.length} catatan'],
            [
              'Dokumentasi Foto Terlampir',
              '$totalEmbeddedPhotos foto (terkompresi rapi)',
            ],
          ]),
          if (financeSummary.expenseByCategory.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            ..._buildExpenseChartWidgets(
              financeSummary,
              heading: 'Grafik Porsi Biaya Semua Siklus',
            ),
          ],
          if (cycles.isNotEmpty && transactions.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            ..._buildCycleComparisonChartWidgets(cycles, transactions),
          ],
          pw.SizedBox(height: 14),
          _sectionTitle('3. Daftar Petak & Siklus Tanam'),
          if (cycles.isEmpty)
            pw.Text('Belum ada siklus tanam.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 9),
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
                  c.variety,
                  _dateFmt.format(c.plantingDate),
                  c.status.toUpperCase(),
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 14),
          _sectionTitle('4. Inventaris Barang'),
          if (inventoryItems.isEmpty)
            pw.Text('Belum ada data inventaris barang.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 9),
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
          pw.SizedBox(height: 14),
          _sectionTitle('5. Stok Jenis Bibit'),
          if (seedStocks.isEmpty)
            pw.Text('Belum ada data jenis bibit.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 9),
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
          pw.SizedBox(height: 14),
          _sectionTitle('6. Rincian Transaksi Keuangan (${transactions.length})'),
          if (transactions.isEmpty)
            pw.Text('Belum ada catatan transaksi keuangan.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8.5,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const [
                'Tanggal',
                'Siklus',
                'Tipe',
                'Kategori/Saluran',
                'Berat (kg)',
                'Nominal',
                'Foto',
              ],
              data: transactions.map((tx) {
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
          if (beds.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _sectionTitle(
              '7. Uji Coba Bedengan & Perbandingan (${beds.length} bedengan)',
            ),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8.5,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const [
                'Bedengan',
                'Pokok',
                'Bibit',
                'Pupuk',
                'Biaya',
                'Panen (kg)',
                'kg/Pokok',
                'Laba Bersih',
              ],
              data: beds
                  .map(
                    (b) => [
                      b.bedName,
                      b.plantCount.toString(),
                      b.seedVariety,
                      b.fertilizerType.split('(').first.trim(),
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
            if (beds.any((b) => b.isHarvested)) ...[
              pw.SizedBox(height: 10),
              ..._buildBedComparisonChartWidgets(
                beds,
                heading: 'Grafik Perbandingan Hasil & Rekomendasi Bedengan',
              ),
            ],
          ],
          if (activityLogs.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _sectionTitle(
              '8. Riwayat Aktivitas Terbaru (${activityLogs.take(40).length} entri)',
            ),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8.5,
              ),
              headerDecoration:
                  pw.BoxDecoration(color: PdfColor.fromHex('#2E7D32')),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const ['Waktu', 'Kategori', 'Aktivitas', 'Keterangan'],
              data: activityLogs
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
          ],
          if (bedPhotoCards.isNotEmpty ||
              txPhotoCards.isNotEmpty ||
              invPhotoCards.isNotEmpty ||
              pestPhotoCards.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            _sectionTitle('9. Lampiran Dokumentasi Foto Lengkap'),
            if (bedPhotoCards.isNotEmpty)
              ..._buildPhotoGridWidgets(
                sectionTitle:
                    '9A. Dokumentasi Perkembangan Bedengan (${bedPhotoCards.length} foto)',
                cards: bedPhotoCards,
              ),
            if (txPhotoCards.isNotEmpty)
              ..._buildPhotoGridWidgets(
                sectionTitle:
                    '9B. Dokumentasi Nota & Bukti Keuangan (${txPhotoCards.length} foto)',
                cards: txPhotoCards,
              ),
            if (invPhotoCards.isNotEmpty)
              ..._buildPhotoGridWidgets(
                sectionTitle:
                    '9C. Dokumentasi Inventaris Barang (${invPhotoCards.length} foto)',
                cards: invPhotoCards,
              ),
            if (pestPhotoCards.isNotEmpty)
              ..._buildPhotoGridWidgets(
                sectionTitle:
                    '9D. Dokumentasi Hama, Penyakit & Dataset AI (${pestPhotoCards.length} foto)',
                cards: pestPhotoCards,
              ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // 3. EXCEL (.XLSX) LAPORAN AKHIR MENYELURUH (MULTI-SHEET MURNI DART)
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

    final sheets = <({String name, List<List<Object?>> rows})>[
      (
        name: 'Ringkasan',
        rows: [
          ['LAPORAN AKHIR SIKONG', ''],
          ['Tanggal Ekspor', _dateTimeFmt.format(DateTime.now())],
          ['Nama Petani', farmer.name],
          ['Username', farmer.username],
          ['Kelompok Tani', farmer.farmerGroup],
          ['Desa / Wilayah', farmer.village],
          ['Luas Tanah Profil (ha)', farmer.totalLandHa],
          ['Total Luas Petak (ha)', totalPlotsHa],
          ['Jumlah Petak', plots.length],
          ['Jumlah Siklus Tanam', cycles.length],
          ['Total Biaya / Modal (Rp)', financeSummary.totalExpense],
          ['Total Pemasukan (Rp)', financeSummary.totalIncome],
          ['Untung / Rugi Bersih (Rp)', financeSummary.netProfit],
          ['Total Panen (kg)', financeSummary.totalHarvestKg],
          ['Total Unit Inventaris', totalInventoryQty],
          ['Total Harga Inventaris (Rp)', totalInventoryVal],
          ['Total Stok Bibit', totalSeedQty],
          ['Total Nilai Bibit (Rp)', totalSeedVal],
          ['Jumlah Catatan Hama/AI', pestLogs.length],
          ['Jumlah Bedengan Uji Coba', beds.length],
          ['Jumlah Riwayat Aktivitas', activityLogs.length],
        ],
      ),
      (
        name: 'Keuangan',
        rows: [
          ['Tanggal', 'Siklus', 'Tipe', 'Kategori', 'Saluran Jual', 'Berat (kg)', 'Nominal (Rp)', 'Jml Foto', 'Catatan'],
          ...transactions.map((tx) => [
                _dateFmt.format(tx.txDate),
                cycleMap[tx.cycleId]?.name ?? '-',
                tx.isIncome ? 'Pemasukan' : 'Biaya',
                tx.category,
                tx.salesChannel,
                tx.weightKg,
                tx.amountIdr,
                tx.photos.length,
                tx.note,
              ]),
        ],
      ),
      (
        name: 'Inventaris',
        rows: [
          ['Nama Barang', 'Kondisi', 'Jumlah', 'Harga Satuan (Rp)', 'Subtotal (Rp)', 'Jml Foto', 'Catatan'],
          ...inventoryItems.map((item) => [
                item.name,
                item.condition,
                item.quantity,
                item.priceIdr,
                item.totalPriceIdr,
                item.allPhotos.length,
                item.note,
              ]),
          ['TOTAL HARGA INVENTARIS', '', totalInventoryQty, '', totalInventoryVal, '', ''],
        ],
      ),
      (
        name: 'Jenis_Bibit',
        rows: [
          ['Jenis Bibit', 'Jumlah Bibit', 'Asal Bibit', 'Harga Satuan (Rp)', 'Total Nilai (Rp)', 'Kondisi Bibit'],
          ...seedStocks.map((s) => [
                s.seedType,
                s.quantity,
                s.origin,
                s.priceIdr,
                s.totalPriceIdr,
                s.condition,
              ]),
          ['TOTAL BIBIT', totalSeedQty, '', '', totalSeedVal, ''],
        ],
      ),
      (
        name: 'Petak_Siklus',
        rows: [
          ['Nama Petak', 'Luas (ha)', 'Jenis Tanah', 'pH', 'Nama Siklus', 'Varietas', 'Tanggal Tanam', 'Status'],
          ...cycles.map((c) {
            final plot = plotMap[c.plotId];
            return [
              plot?.name ?? '-',
              plot?.areaHa ?? 0,
              plot?.soilType ?? '-',
              plot?.soilPh ?? '',
              c.name,
              c.variety,
              _dateFmt.format(c.plantingDate),
              c.status,
            ];
          }),
        ],
      ),
      (
        name: 'Bedengan',
        rows: [
          [
            'Periode',
            'Bedengan',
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
          ...beds.map((b) => [
                cycleMap[b.cycleId]?.name ?? '-',
                b.bedName,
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
              ]),
        ],
      ),
      (
        name: 'Riwayat_Aktivitas',
        rows: [
          ['Waktu', 'Kategori', 'Aksi', 'Aktivitas', 'Keterangan'],
          ...activityLogs.map((a) => [
                _dateTimeFmt.format(a.timestamp),
                a.category,
                a.action,
                a.title,
                a.detail,
              ]),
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
    int maxWidth = 640,
    int quality = 72,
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
        // Jika decode/resize gagal, gunakan bytes asli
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
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: items.map((it) {
            final expRatio = (it.summary.totalExpense / maxVal).clamp(0.0, 1.0);
            final incRatio = (it.summary.totalIncome / maxVal).clamp(0.0, 1.0);
            final netColor = it.summary.netProfit >= 0
                ? PdfColor.fromHex('#2E7D32')
                : PdfColor.fromHex('#C62828');
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        it.cycle.name,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Laba: ${ReportService.formatRupiah(it.summary.netProfit)}',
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
          }).toList(),
        ),
      ),
    ];
  }

  static List<pw.Widget> _buildBedComparisonChartWidgets(
    List<PlantingBed> beds, {
    String heading = 'Grafik Perbandingan Hasil Bedengan',
  }) {
    final report = BedAnalysisService.analyze(beds);
    final harvested = report.harvestedBeds;
    if (harvested.isEmpty) return const [];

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
          'Kesimpulan Kebun: ${report.recommendation}',
          style: const pw.TextStyle(fontSize: 8.5),
        ),
      ),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: harvested.map((b) {
            final kgRatio = (b.kgPerPlant / maxKg).clamp(0.0, 1.0);
            final profitRatio =
                (b.netProfitPerPlant.clamp(0, maxProfit) / maxProfit)
                    .clamp(0.0, 1.0);
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 7),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${b.bedName} • ${b.seedVariety} • ${b.fertilizerType.split('(').first.trim()}',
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
          }).toList(),
        ),
      ),
    ];
  }

  static pw.Widget _pdfBarRow({
    required String label,
    required double ratio,
    required PdfColor barColor,
    required String valueText,
    double labelWidth = 105,
  }) {
    const trackWidth = 220.0;
    final filledWidth = (trackWidth * ratio.clamp(0.0, 1.0)).clamp(2.0, trackWidth);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: labelWidth,
            child: pw.Text(
              label,
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Container(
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
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              valueText,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _buildPhotoGridWidgets({
    required String sectionTitle,
    required List<_PdfPhotoCard> cards,
  }) {
    if (cards.isEmpty) return const [];
    const perRow = 3;
    final widgets = <pw.Widget>[
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 6),
        child: pw.Text(
          sectionTitle,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColor.fromHex('#2E7D32'),
          ),
        ),
      ),
    ];

    for (var i = 0; i < cards.length; i += perRow) {
      final slice = cards.sublist(i, math.min(i + perRow, cards.length));
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var j = 0; j < perRow; j++) ...[
                if (j > 0) pw.SizedBox(width: 8),
                if (j < slice.length)
                  pw.Expanded(
                    child: pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(
                          color: PdfColors.grey300,
                          width: 0.7,
                        ),
                        borderRadius: pw.BorderRadius.circular(5),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          pw.ClipRRect(
                            horizontalRadius: 4,
                            verticalRadius: 4,
                            child: pw.Image(
                              slice[j].image,
                              height: 108,
                              fit: pw.BoxFit.cover,
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.all(5),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  slice[j].title,
                                  maxLines: 1,
                                  style: pw.TextStyle(
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(height: 1),
                                pw.Text(
                                  slice[j].subtitle,
                                  maxLines: 2,
                                  style: const pw.TextStyle(
                                    fontSize: 7,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  pw.Expanded(child: pw.SizedBox()),
              ],
            ],
          ),
        ),
      );
    }

    return widgets;
  }

  // ---------------------------------------------------------------------------
  // PDF WIDGET HELPERS
  // ---------------------------------------------------------------------------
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
            title,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            subtitle,
            style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: PdfColor.fromHex('#1B5E20'),
        ),
      ),
    );
  }

  static pw.Widget _infoGrid(List<List<String>> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(3),
      },
      children: rows
          .map(
            (r) => pw.TableRow(
              children: [
                pw.Container(
                  color: PdfColors.grey100,
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(
                    r[0],
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 9.5,
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(r[1], style: const pw.TextStyle(fontSize: 9.5)),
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
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PURE-DART STANDARD .XLSX BUILDER (OFFICE OPEN XML + PKZIP STORED)
  // ---------------------------------------------------------------------------
  static Uint8List _buildXlsxBytes(
    List<({String name, List<List<Object?>> rows})> sheets,
  ) {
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
          Uint8List.fromList(utf8.encode(_buildWorksheetXml(sheets[i].rows)));
    }

    files['[Content_Types].xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\n'
        '  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\n'
        '  <Default Extension="xml" ContentType="application/xml"/>\n'
        '  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>\n'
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

  static String _buildWorksheetXml(List<List<Object?>> rows) {
    final buf = StringBuffer();
    buf.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    buf.writeln(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    );
    buf.writeln('  <sheetData>');
    for (var r = 0; r < rows.length; r++) {
      final rowNum = r + 1;
      buf.write('    <row r="$rowNum">');
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        final colRef = '${_colLetter(c)}$rowNum';
        final val = row[c];
        if (val == null) continue;
        if (val is num) {
          buf.write('<c r="$colRef" t="n"><v>$val</v></c>');
        } else {
          final text = _xmlEscape(val.toString());
          buf.write('<c r="$colRef" t="inlineStr"><is><t>$text</t></is></c>');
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

      // Local File Header (30 bytes + name)
      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034b50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little); // version needed
      localHeader.setUint16(6, 0, Endian.little); // flags
      localHeader.setUint16(8, 0, Endian.little); // method: stored
      localHeader.setUint16(10, 0, Endian.little); // mod time
      localHeader.setUint16(12, 0x5421, Endian.little); // mod date
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, size, Endian.little);
      localHeader.setUint32(22, size, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little);

      out.add(localHeader.buffer.asUint8List());
      out.add(nameBytes);
      out.add(data);

      // Central Directory Header (46 bytes + name)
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

    // End of Central Directory Record (22 bytes)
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
