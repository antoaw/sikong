import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/bed_analysis_service.dart';
import '../services/excel_template_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../utils/rupiah_input_formatter.dart';
import '../widgets/active_plot_banner.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';

class BedsScreen extends StatefulWidget {
  final AppState appState;
  final bool embedded;

  const BedsScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  @override
  State<BedsScreen> createState() => _BedsScreenState();
}

class _BedsScreenState extends State<BedsScreen> {
  bool _compareAllPeriods = false;

  static const _fertilizerTypes = [
    'Tanpa Pupuk (Kontrol)',
    'Pupuk Kompos / Kandang',
    'Pupuk Kimia (Urea/SP-36/KCl)',
    'Campuran (Kompos + Kimia + Dolomit)',
    'Pupuk Organik Cair / Lainnya',
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final cycle = widget.appState.activeCycle;
        final plot = widget.appState.plotForCycle(cycle);
        final cycleBeds = cycle == null
            ? <PlantingBed>[]
            : widget.appState.bedsForCycle(cycle.id);
        final analysisSource =
            _compareAllPeriods ? widget.appState.beds : cycleBeds;
        final report = BedAnalysisService.analyze(analysisSource);

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: widget.embedded
                ? null
                : AppBar(
                    title: const Text('Bedengan & Uji Perlakuan'),
                    actions: [
                      ExcelQuickActionButton(
                        appState: widget.appState,
                        type: ImportDataType.bedengan,
                      ),
                      const HelpActionButton(screenKey: 'bedengan'),
                    ],
                    bottom: TabBar(
                      tabs: [
                        Tab(
                          icon: const Icon(Icons.view_agenda_outlined),
                          text: 'Bedengan (${cycleBeds.length})',
                        ),
                        const Tab(
                          icon: Icon(Icons.analytics_outlined),
                          text: 'Perbandingan Hasil',
                        ),
                      ],
                    ),
                  ),
            floatingActionButton: cycle == null
                ? null
                : FloatingActionButton.extended(
                    heroTag: 'fab_beds',
                    onPressed: () => _showBedDialog(context, cycle: cycle),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Bedengan'),
                  ),
            body: cycle == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Buat petak & periode tanam dulu di Kebun > Petak.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      ActivePlotSwitcherBar(appState: widget.appState),
                      if (widget.embedded)
                        Material(
                          color: Colors.green.shade50,
                          child: TabBar(
                            tabs: [
                              Tab(text: 'Bedengan (${cycleBeds.length})'),
                              const Tab(text: 'Perbandingan Hasil'),
                            ],
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: CollapsibleGuideBanner(
                          title: 'Cara Pakai Bedengan, Uji Pupuk & Impor Excel',
                          steps: [
                            'Tambahkan beberapa bedengan (misal Bedengan 1 pupuk kompos, Bedengan 2 tanpa pupuk) untuk membandingkan hasil akhirnya.',
                            'Anda bisa unggah banyak foto perkembangan per bedengan atau impor sekaligus lewat file Excel / ZIP (+ foto) dari ikon Excel di atas.',
                            'Setelah minimal 2 bedengan punya data panen, buka tab "Perbandingan Hasil" untuk melihat bedengan terbaik & alasannya.',
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: GlossaryText(
                          'Bandingkan bedengan uji coba, stok stek, dan perlakuan pupuk (dolomit, SP-36, KCl) untuk melihat laba bersih terbaik.',
                          style: TextStyle(fontSize: 12.5, color: Colors.black54),
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildBedsListTab(context, plot, cycle, cycleBeds),
                            _buildComparisonTab(context, report),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildBedsListTab(
    BuildContext context,
    Plot? plot,
    PlantingCycle cycle,
    List<PlantingBed> beds,
  ) {
    final totalPlants = beds.fold<int>(0, (s, b) => s + b.plantCount);
    final totalCost = beds.fold<double>(0, (s, b) => s + b.treatmentCostIdr);
    final harvestedCount = beds.where((b) => b.isHarvested).length;
    final dateFmt = DateFormat('dd MMM yyyy');

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
      children: [
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${plot?.name ?? 'Petak'} — ${cycle.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.eco, size: 16),
                      label: Text('$totalPlants pokok tertanam'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(
                        'Biaya: ${ReportService.formatRupiah(totalCost)}',
                      ),
                    ),
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline, size: 16),
                      label: Text('$harvestedCount/${beds.length} panen'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Catat beda bibit, pupuk, & biaya tiap bedengan untuk dibandingkan hasil akhirnya.',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (beds.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada bedengan di periode ini.\nContoh: Bedengan 1 (100 pokok, Bibit A, Kompos) vs Bedengan 2 (100 pokok, Bibit B, Tanpa Pupuk).',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ...beds.map((bed) {
            final bedPhotos = bed.allPhotos;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _showBedDialog(
                  context,
                  cycle: cycle,
                  existing: bed,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${bed.bedName} • ${bed.plantCount} pokok',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          _fertBadge(bed.fertilizerType),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Bibit: ${bed.seedVariety} • Tanam: ${dateFmt.format(bed.plantedDate)}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      if (bed.fertilizerDetail.isNotEmpty)
                        Text(
                          'Perlakuan: ${bed.fertilizerDetail}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Biaya Perlakuan: ${ReportService.formatRupiah(bed.treatmentCostIdr)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.orange.shade900,
                            ),
                          ),
                          Text(
                            '${ReportService.formatRupiah(bed.costPerPlant)}/pokok',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      if (bed.isHarvested) ...[
                        const Divider(height: 16),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              _kv(
                                'Hasil Panen',
                                '${bed.harvestKg.toStringAsFixed(1)} kg (${bed.kgPerPlant.toStringAsFixed(2)} kg/pokok)',
                              ),
                              _kv(
                                'Biaya Produksi / kg',
                                '${ReportService.formatRupiah(bed.costPerKg)}/kg',
                              ),
                              _kv(
                                'Estimasi Laba Bersih',
                                '${ReportService.formatRupiah(bed.netProfitIdr)} (${ReportService.formatRupiah(bed.netProfitPerPlant)}/pokok)',
                                bold: true,
                                color: bed.netProfitIdr >= 0
                                    ? Colors.green.shade800
                                    : Colors.red.shade700,
                              ),
                              if (bed.qualityNote.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Kualitas: ${bed.qualityNote}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (bedPhotos.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        PhotoThumbnailStrip(
                          photos: bedPhotos,
                          title: '${bed.bedName} (${bed.seedVariety})',
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _showBedDialog(
                              context,
                              cycle: cycle,
                              existing: bed,
                              focusHarvest: true,
                            ),
                            icon: const Icon(Icons.scale_outlined, size: 17),
                            label: Text(
                              bed.isHarvested ? 'Edit Panen' : 'Catat Panen',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Bedengan',
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            onPressed: () => _showBedDialog(
                              context,
                              cycle: cycle,
                              existing: bed,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus Bedengan',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 19,
                              color: Colors.red,
                            ),
                            onPressed: () => _confirmDeleteBed(context, bed),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildComparisonTab(
    BuildContext context,
    BedComparisonReport report,
  ) {
    final harvested = report.harvestedBeds;
    double maxKgPerPlant = 0.1;
    double maxProfitPerPlant = 1;
    for (final b in harvested) {
      maxKgPerPlant = math.max(maxKgPerPlant, b.kgPerPlant);
      maxProfitPerPlant = math.max(maxProfitPerPlant, b.netProfitPerPlant.abs());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      children: [
        Card(
          child: SwitchListTile(
            title: const Text(
              'Bandingkan Semua Periode / Bulan',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            subtitle: Text(
              _compareAllPeriods
                  ? 'Menampilkan perbandingan gabungan dari semua bulan tanam.'
                  : 'Hanya menampilkan bedengan pada periode aktif saat ini.',
              style: const TextStyle(fontSize: 12),
            ),
            value: _compareAllPeriods,
            onChanged: (v) => setState(() => _compareAllPeriods = v),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: Colors.green),
                    SizedBox(width: 8),
                    Text(
                      'Kesimpulan & Rekomendasi Kebun',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(report.recommendation, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
        if (harvested.length < 2)
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                harvested.isEmpty
                    ? 'Belum ada data panen bedengan. Catat hasil panen minimal 2 bedengan untuk melihat perbandingan antar bedengan.'
                    : 'Baru 1 bedengan yang punya data panen (${harvested.first.bedName}). Catat hasil panen minimal 1 bedengan lagi agar perbandingan antar bedengan tampil lengkap.',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          if (report.highestProfitBed != null)
            Card(
              color: Colors.green.shade100,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.emoji_events, color: Colors.green.shade900),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Bedengan Terbaik Saat Ini',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${report.highestProfitBed!.bedName} (${report.highestProfitBed!.seedVariety} - ${report.highestProfitBed!.fertilizerType.split('(').first.trim()})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Alasan: Menghasilkan ${report.highestProfitBed!.kgPerPlant.toStringAsFixed(2)} kg/pokok '
                      'dengan biaya ${ReportService.formatRupiah(report.highestProfitBed!.costPerKg)}/kg '
                      'dan laba bersih tertinggi ${ReportService.formatRupiah(report.highestProfitBed!.netProfitPerPlant)}/pokok.',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (report.highestYieldBed != null)
                Expanded(
                  child: _winnerCard(
                    'Bobot Tertinggi',
                    report.highestYieldBed!.bedName,
                    '${report.highestYieldBed!.kgPerPlant.toStringAsFixed(2)} kg/pokok',
                    Colors.blue.shade50,
                    Colors.blue.shade800,
                  ),
                ),
              const SizedBox(width: 8),
              if (report.highestProfitBed != null)
                Expanded(
                  child: _winnerCard(
                    'Paling Untung',
                    report.highestProfitBed!.bedName,
                    '${ReportService.formatRupiah(report.highestProfitBed!.netProfitPerPlant)}/pokok',
                    Colors.green.shade50,
                    Colors.green.shade800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Perbandingan Hasil & Laba per Pokok Antar Bedengan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  ...harvested.map((b) {
                    final yieldRatio =
                        (b.kgPerPlant / maxKgPerPlant).clamp(0.0, 1.0);
                    final profitRatio =
                        (b.netProfitPerPlant.clamp(0, maxProfitPerPlant) /
                                maxProfitPerPlant)
                            .clamp(0.0, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${b.bedName} • ${b.seedVariety} • ${b.fertilizerType}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _barRow(
                            'Bobot',
                            yieldRatio,
                            Colors.blue.shade600,
                            '${b.kgPerPlant.toStringAsFixed(2)} kg/pkk',
                          ),
                          const SizedBox(height: 3),
                          _barRow(
                            'Laba',
                            profitRatio,
                            b.netProfitPerPlant >= 0
                                ? Colors.green.shade700
                                : Colors.red.shade600,
                            '${ReportService.formatRupiah(b.netProfitPerPlant)}/pkk',
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _groupStatCard(
            'Perbandingan per Jenis Bibit',
            Icons.grass,
            report.byVariety,
          ),
          const SizedBox(height: 12),
          _groupStatCard(
            'Perbandingan per Perlakuan Pupuk (Hemat vs Optimal)',
            Icons.science,
            report.byFertilizer,
          ),
        ],
      ],
    );
  }

  Widget _winnerCard(
    String badge,
    String title,
    String metric,
    Color bg,
    Color fg,
  ) {
    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              badge.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              metric,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barRow(String label, double ratio, Color color, String trailing) {
    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Text(label, style: const TextStyle(fontSize: 11)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 86,
          child: Text(
            trailing,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _groupStatCard(
    String title,
    IconData icon,
    List<GroupPerformanceStat> stats,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.green.shade800, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            ...stats.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.label} (${s.bedCount} bedengan • ${s.totalPlants} pokok)',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rata-rata: ${s.avgKgPerPlant.toStringAsFixed(2)} kg/pokok • '
                      'Biaya: ${ReportService.formatRupiah(s.avgCostPerPlant)}/pokok (${ReportService.formatRupiah(s.avgCostPerKg)}/kg) • '
                      'Laba: ${ReportService.formatRupiah(s.avgNetProfitPerPlant)}/pokok',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fertBadge(String type) {
    Color bg = Colors.green.shade100;
    if (type.contains('Tanpa Pupuk')) {
      bg = Colors.grey.shade200;
    } else if (type.contains('Kimia')) {
      bg = Colors.blue.shade100;
    } else if (type.contains('Campuran')) {
      bg = Colors.teal.shade100;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        type.split('(').first.trim(),
        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _kv(String k, String v, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: const TextStyle(fontSize: 12)),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBedDialog(
    BuildContext context, {
    required PlantingCycle cycle,
    PlantingBed? existing,
    bool focusHarvest = false,
  }) async {
    final isEdit = existing != null;
    final nextNum = widget.appState.bedsForCycle(cycle.id).length + 1;
    final nameCtrl =
        TextEditingController(text: existing?.bedName ?? 'Bedengan $nextNum');
    final countCtrl = TextEditingController(
      text: existing != null ? existing.plantCount.toString() : '100',
    );
    final varietyCtrl = TextEditingController(
      text: existing?.seedVariety ?? cycle.variety,
    );
    final fertDetailCtrl =
        TextEditingController(text: existing?.fertilizerDetail ?? '');
    final costCtrl = TextEditingController(
      text: RupiahInputFormatter.formatInitial(existing?.treatmentCostIdr),
    );
    final harvestedPlantsCtrl = TextEditingController(
      text: (existing != null && existing.harvestedPlants > 0)
          ? existing.harvestedPlants.toString()
          : '',
    );
    final harvestKgCtrl = TextEditingController(
      text: (existing != null && existing.harvestKg > 0)
          ? existing.harvestKg.toString()
          : '',
    );
    final priceKgCtrl = TextEditingController(
      text: RupiahInputFormatter.formatInitial(
        existing?.harvestPricePerKg ?? 1800,
      ),
    );
    final qualityCtrl =
        TextEditingController(text: existing?.qualityNote ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');

    String fertType =
        (existing != null && _fertilizerTypes.contains(existing.fertilizerType))
            ? existing.fertilizerType
            : _fertilizerTypes[1];
    DateTime plantedDate = existing?.plantedDate ?? cycle.plantingDate;
    List<PhotoAttachment> tempPhotos =
        List<PhotoAttachment>.of(existing?.allPhotos ?? const []);
    final seedNames = widget.appState.seedStocks
        .map((s) => s.seedType)
        .toSet()
        .toList();
    String? nameErr;
    String? countErr;
    String? costErr;
    String? harvestErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentCount = int.tryParse(countCtrl.text.trim()) ?? 0;
          final stockCheck = widget.appState.checkSeedStockForBed(
            cycleId: cycle.id,
            newPlantCount: currentCount > 0 ? currentCount : 0,
            editingBedId: existing?.id,
          );
          final cycleTxs = widget.appState
              .transactionsForCycle(cycle.id)
              .where((t) => !t.isIncome)
              .toList();

          return AlertDialog(
            title: Text(
              focusHarvest
                  ? 'Catat Hasil Panen • ${existing?.bedName ?? ''}'
                  : (isEdit ? 'Edit Bedengan' : 'Tambah Bedengan Baru'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nama Bedengan',
                      errorText: nameErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: countCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Jumlah Pokok di Bedengan Ini',
                      errorText: countErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  if (stockCheck.shortage > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade400),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.orange.shade800,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Stok bibit ${stockCheck.stock}, kebutuhan bedengan ${stockCheck.totalNeeded}. '
                              'Kurang ${stockCheck.shortage} stek. (Tetap bisa disimpan)',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: varietyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Jenis / Nama Bibit',
                      hintText: 'mis. Bibit A / Singkong Mentega',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (seedNames.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: seedNames
                          .take(4)
                          .map(
                            (name) => ActionChip(
                              label: Text(name, style: const TextStyle(fontSize: 11)),
                              onPressed: () =>
                                  setDialogState(() => varietyCtrl.text = name),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(fertType),
                    initialValue: fertType,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Perlakuan Pupuk',
                      border: OutlineInputBorder(),
                    ),
                    items: _fertilizerTypes
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(f, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => fertType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: fertDetailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Detail Pupuk & Dosis',
                      hintText: 'mis. Kompos 2 karung',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Biaya Pupuk & Bibit Bedengan (Rp)',
                      prefixText: 'Rp ',
                      helperText: 'Isi 0 jika tanpa biaya tambahan',
                      helperMaxLines: 2,
                      errorText: costErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.auto_fix_high, size: 15),
                        label: const Text(
                          'Hitung dari Stok Bibit',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          final matchSeed = widget.appState.seedStocks
                              .where(
                                (s) =>
                                    s.seedType.toLowerCase() ==
                                    varietyCtrl.text.trim().toLowerCase(),
                              )
                              .toList();
                          final seedUnitPrice = matchSeed.isNotEmpty
                              ? matchSeed.first.priceIdr
                              : (widget.appState.totalSeedQuantity > 0
                                  ? widget.appState.totalSeedValue /
                                      widget.appState.totalSeedQuantity
                                  : 0.0);
                          final estSeedCost =
                              (currentCount > 0 ? currentCount : 100) *
                                  seedUnitPrice;
                          setDialogState(() {
                            costCtrl.text = RupiahInputFormatter.formatDigits(
                              estSeedCost.round().toString(),
                            );
                          });
                        },
                      ),
                      if (cycleTxs.isNotEmpty)
                        ActionChip(
                          avatar: const Icon(Icons.account_balance_wallet,
                              size: 15),
                          label: const Text(
                            'Ambil dari Keuangan',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () async {
                            final pickedCost = await showDialog<double>(
                              context: ctx,
                              builder: (pCtx) {
                                final totalCycleCost = cycleTxs.fold<double>(
                                  0,
                                  (s, t) => s + t.amountIdr,
                                );
                                final totalBedCount =
                                    widget.appState.bedsForCycle(cycle.id).length +
                                        (existing == null ? 1 : 0);
                                final avgShare = totalBedCount > 0
                                    ? totalCycleCost / totalBedCount
                                    : totalCycleCost;
                                return AlertDialog(
                                  title: const Text('Ambil Biaya dari Keuangan'),
                                  content: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ListTile(
                                          dense: true,
                                          leading: const Icon(Icons.pie_chart),
                                          title: const Text(
                                            'Bagi rata biaya siklus ini',
                                          ),
                                          subtitle: Text(
                                            '${ReportService.formatRupiah(avgShare)} / bedengan',
                                          ),
                                          onTap: () =>
                                              Navigator.pop(pCtx, avgShare),
                                        ),
                                        const Divider(),
                                        ...cycleTxs.map(
                                          (t) => ListTile(
                                            dense: true,
                                            title: Text(t.category),
                                            subtitle: Text(
                                              t.note.isEmpty
                                                  ? DateFormat('dd MMM yyyy')
                                                      .format(t.txDate)
                                                  : t.note,
                                            ),
                                            trailing: Text(
                                              ReportService.formatRupiah(
                                                t.amountIdr,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            onTap: () =>
                                                Navigator.pop(pCtx, t.amountIdr),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                            if (pickedCost != null) {
                              setDialogState(() {
                                costCtrl.text =
                                    RupiahInputFormatter.formatDigits(
                                  pickedCost.round().toString(),
                                );
                              });
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal Tanam Bedengan'),
                    subtitle: Text(DateFormat('dd MMM yyyy').format(plantedDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: plantedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => plantedDate = picked);
                      }
                    },
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Hasil Akhir Panen (isi saat panen / uji sampel)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: harvestKgCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Total Panen (kg)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: harvestedPlantsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Pokok Dipanen',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceKgCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Nilai / Harga Jual per kg (Rp)',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kualitas Umbi (mis. besar, manis, cocok keripik)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  MultiPhotoEditorField(
                    photos: tempPhotos,
                    label: 'Foto Perkembangan Bedengan',
                    captionSuggestions: const [
                      'Baru tanam',
                      'Umur 1 bln',
                      'Pemupukan',
                      'Umur 3 bln',
                      'Umur 6 bln',
                      'Hasil panen',
                    ],
                    onChanged: (next) =>
                        setDialogState(() => tempPhotos = next),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Lainnya (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (harvestErr != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      harvestErr!,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  final bName = nameCtrl.text.trim();
                  final plantCount = int.tryParse(countCtrl.text.trim());
                  final cost = RupiahInputFormatter.parse(costCtrl.text);
                  final harvestKgText = harvestKgCtrl.text.trim();
                  final harvestKg = harvestKgText.isEmpty
                      ? 0.0
                      : double.tryParse(harvestKgText.replaceAll(',', '.'));
                  final harvestedPlantsText = harvestedPlantsCtrl.text.trim();
                  final harvestedPlants = harvestedPlantsText.isEmpty
                      ? 0
                      : int.tryParse(harvestedPlantsText);
                  final pricePerKg =
                      RupiahInputFormatter.parse(priceKgCtrl.text);

                  String? nE;
                  String? cntE;
                  String? cE;
                  String? hE;
                  if (bName.isEmpty) {
                    nE = 'Nama bedengan wajib diisi.';
                  }
                  if (plantCount == null || plantCount <= 0) {
                    cntE = 'Jumlah pokok wajib diisi minimal 1.';
                  }
                  if (cost < 0) {
                    cE = 'Biaya tidak boleh negatif.';
                  }
                  if (harvestKg == null ||
                      harvestKg < 0 ||
                      harvestedPlants == null ||
                      harvestedPlants < 0 ||
                      pricePerKg < 0) {
                    hE = 'Angka panen & harga tidak boleh negatif atau tidak valid.';
                  }
                  if (nE != null || cntE != null || cE != null || hE != null) {
                    setDialogState(() {
                      nameErr = nE;
                      countErr = cntE;
                      costErr = cE;
                      harvestErr = hE;
                    });
                    return;
                  }

                  final savedPhotos =
                      await BackupService.persistPhotoAttachments(
                    photos: tempPhotos,
                    subfolder: 'sikong_bed_photos',
                    prefix: bName,
                  );

                  await widget.appState.saveBed(
                    existingId: existing?.id,
                    cycleId: cycle.id,
                    bedName: bName,
                    plantCount: plantCount!,
                    seedVariety: varietyCtrl.text.isEmpty
                        ? 'Lokal'
                        : varietyCtrl.text,
                    fertilizerType: fertType,
                    fertilizerDetail: fertDetailCtrl.text,
                    treatmentCostIdr: cost,
                    plantedDate: plantedDate,
                    harvestedPlants: harvestedPlants!,
                    harvestKg: harvestKg!,
                    harvestPricePerKg: pricePerKg <= 0 ? 1800 : pricePerKg,
                    qualityNote: qualityCtrl.text,
                    photoPath:
                        savedPhotos.isNotEmpty ? savedPhotos.first.path : null,
                    photos: savedPhotos,
                    note: noteCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (stockCheck.shortage > 0 && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.orange.shade800,
                        content: Text(
                          'Pengingat stok: Stok bibit ${stockCheck.stock}, '
                          'kebutuhan bedengan ${stockCheck.totalNeeded}. '
                          'Kurang ${stockCheck.shortage} stek.',
                        ),
                      ),
                    );
                  }
                },
                child: Text(isEdit ? 'Simpan' : 'Tambah'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteBed(BuildContext context, PlantingBed bed) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Bedengan?'),
        content: Text('Data "${bed.bedName}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.appState.deleteBed(bed);
    }
  }
}
