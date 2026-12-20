import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/excel_template_service.dart';
import '../services/export_service.dart';
import '../services/progress_analytics_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../utils/rupiah_input_formatter.dart';
import '../widgets/active_plot_banner.dart';
import '../widgets/donut_chart_widget.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';

class FinanceScreen extends StatefulWidget {
  final AppState appState;
  final bool embedded;

  const FinanceScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  String _txFilter = 'semua'; // semua | expense | income

  AppState get appState => widget.appState;

  static const _expenseCategories = [
    'Bibit / Stek',
    'Pupuk & Dolomit',
    'Olah Lahan',
    'Tenaga Kerja',
    'Pengendalian Hama',
    'Transport / Panen',
    'Lainnya',
  ];

  static const _salesChannels = [
    'Jual Mentah (Tengkulak)',
    'Jual Mentah (Eceran)',
    'Olahan Keripik',
    'Pakan Ternak / Silase',
    'Lainnya',
  ];

  @override
  Widget build(BuildContext context) {
    final cycle = appState.activeCycle;
    final plot = appState.plotForCycle(cycle);
    final farmer = appState.farmer;
    final txList = cycle == null
        ? <FarmTransaction>[]
        : appState.transactionsForCycle(cycle.id);
    final summary = ReportService.summarize(txList);

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Keuangan & Grafik'),
              actions: [
                ExcelQuickActionButton(
                  appState: appState,
                  type: ImportDataType.transaksi,
                ),
                const HelpActionButton(screenKey: 'transaksi'),
                if (cycle != null)
                  IconButton(
                    tooltip: 'Ekspor CSV Transaksi',
                    icon: const Icon(Icons.table_view_outlined),
                    onPressed: () async {
                      final csv = ReportService.formatCsvTransactions(txList);
                      final safeName = cycle.name
                          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
                      await BackupService.shareFileContent(
                        filename: 'sikong_keuangan_$safeName.csv',
                        content: csv,
                        message:
                            'Data transaksi keuangan UbiTrack — ${cycle.name}',
                      );
                    },
                  ),
              ],
            ),
      body: cycle == null || plot == null || farmer == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Buat petak & siklus tanam dulu di menu Kebun > Petak.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
            )
          : Column(
              children: [
                ActivePlotSwitcherBar(appState: appState),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                _buildSummaryCard(
                  context,
                  farmer: farmer,
                  plot: plot,
                  cycle: cycle,
                  txList: txList,
                  summary: summary,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                        ),
                        onPressed: () => _showTxDialog(
                          context,
                          cycle: cycle,
                          isIncome: false,
                        ),
                        icon: const Icon(Icons.remove_circle_outline),
                        label: const Text('Catat Biaya'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                        ),
                        onPressed: () => _showTxDialog(
                          context,
                          cycle: cycle,
                          isIncome: true,
                        ),
                        icon: const Icon(Icons.add_circle_outline),
                        label: const Text('Catat Panen'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildExpenseDonutCard(txList, summary.totalExpense),
                if (summary.expenseByCategory.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildExpenseBreakdownChart(summary),
                ],
                if (appState.cycles.length > 1) ...[
                  const SizedBox(height: 14),
                  _buildCycleComparisonChart(),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Riwayat Transaksi (ketuk untuk edit)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Semua'),
                      selected: _txFilter == 'semua',
                      onSelected: (_) => setState(() => _txFilter = 'semua'),
                    ),
                    ChoiceChip(
                      label: const Text('Biaya'),
                      selected: _txFilter == 'expense',
                      onSelected: (_) => setState(() => _txFilter = 'expense'),
                    ),
                    ChoiceChip(
                      label: const Text('Panen / Masuk'),
                      selected: _txFilter == 'income',
                      onSelected: (_) => setState(() => _txFilter = 'income'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (txList
                    .where(
                      (t) => _txFilter == 'semua' || t.type == _txFilter,
                    )
                    .isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Belum ada catatan transaksi untuk filter ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...txList
                      .where(
                        (t) => _txFilter == 'semua' || t.type == _txFilter,
                      )
                      .map((tx) => _buildTxTile(context, cycle, tx)),
                  ],
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildExpenseDonutCard(
    List<FarmTransaction> txList,
    double totalExpense,
  ) {
    final slicesData =
        ProgressAnalyticsService.computeExpenseByCategory(txList);
    final colors = [
      Colors.green.shade700,
      Colors.blue.shade700,
      Colors.orange.shade700,
      Colors.purple.shade700,
      Colors.blueGrey.shade600,
    ];
    final donutSlices = slicesData.asMap().entries.map((e) {
      return DonutSlice(
        id: e.value.label,
        label: e.value.label,
        value: e.value.amountIdr,
        color: colors[e.key % colors.length],
        valueText: ReportService.formatRupiah(e.value.amountIdr),
      );
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Biaya per Kategori',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
            ),
            const SizedBox(height: 4),
            const GlossaryText(
              'Bandingkan pos biaya terbesar terhadap omzet dan laba bersih kebun Anda.',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            DonutChartWidget(
              slices: donutSlices,
              centerTitle: totalExpense > 0
                  ? ReportService.formatRupiah(totalExpense)
                  : 'Rp 0',
              centerSubtitle: 'Total Biaya',
              emptyMessage:
                  'Belum ada catatan biaya. Tekan "Catat Biaya" untuk mulai mencatat.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required FarmerProfile farmer,
    required Plot plot,
    required PlantingCycle cycle,
    required List<FarmTransaction> txList,
    required ProfitLossSummary summary,
  }) {
    final isProfit = summary.netProfit >= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${plot.name} (${plot.areaHa} ha) • ${cycle.name}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const Divider(height: 18),
            _line(
              'Total Modal / Biaya',
              ReportService.formatRupiah(summary.totalExpense),
            ),
            _line(
              'Total Pemasukan',
              ReportService.formatRupiah(summary.totalIncome),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isProfit ? 'UNTUNG BERSIH' : 'RUGI BERSIH',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  ReportService.formatRupiah(summary.netProfit),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: isProfit
                        ? Colors.green.shade800
                        : Colors.red.shade700,
                  ),
                ),
              ],
            ),
            if (summary.totalHarvestKg > 0) ...[
              const Divider(height: 18),
              _line(
                'Total Hasil Panen',
                '${summary.totalHarvestKg.toStringAsFixed(0)} kg '
                    '(${(summary.totalHarvestKg / 1000).toStringAsFixed(2)} ton)',
              ),
              _line(
                'Biaya Produksi / kg',
                '${ReportService.formatRupiah(summary.costPerKg)}/kg',
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF128C7E),
                ),
                onPressed: () async {
                  final opts = await _askPdfOptions(context);
                  if (opts == null) return;
                  final pdfBytes = await ExportService.generateCycleFinancePdf(
                    farmer: farmer,
                    plot: plot,
                    cycle: cycle,
                    transactions: txList,
                    beds: appState.bedsForCycle(cycle.id),
                    includePhotos: opts.includePhotos,
                    photoQuality: opts.quality,
                  );
                  await BackupService.shareBinaryFile(
                    filename: ExportService.buildReportFileName('pdf'),
                    bytes: pdfBytes,
                    mimeType: 'application/pdf',
                    message:
                        'Laporan Untung-Rugi Singkong (PDF) — ${plot.name} (${cycle.name})',
                  );
                },
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Bagikan Laporan PDF ke WhatsApp'),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pilih WhatsApp pada menu berbagi untuk mengirim dokumen PDF ke grup kelompok tani.',
              style: TextStyle(fontSize: 11, color: Colors.black54),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseBreakdownChart(ProfitLossSummary summary) {
    final entries = summary.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = summary.totalExpense <= 0 ? 1.0 : summary.totalExpense;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bar_chart, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'Grafik Porsi Biaya Siklus Ini',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...entries.map((entry) {
              final ratio = (entry.value / total).clamp(0.0, 1.0);
              final pct = (ratio * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(entry.key, style: const TextStyle(fontSize: 12)),
                        Text(
                          '${ReportService.formatRupiah(entry.value)} ($pct%)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCycleComparisonChart() {
    final items = appState.cycles.take(5).map((c) {
      final sum = ReportService.summarize(appState.transactionsForCycle(c.id));
      return (cycle: c, summary: sum);
    }).toList();

    double maxVal = 1;
    for (final it in items) {
      maxVal = math.max(maxVal, it.summary.totalExpense);
      maxVal = math.max(maxVal, it.summary.totalIncome);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.insights, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Perbandingan Antar Siklus / Musim',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...items.map((it) {
              final expRatio = (it.summary.totalExpense / maxVal).clamp(0.0, 1.0);
              final incRatio = (it.summary.totalIncome / maxVal).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            it.cycle.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          'Laba: ${ReportService.formatRupiah(it.summary.netProfit)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: it.summary.netProfit >= 0
                                ? Colors.green.shade800
                                : Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _miniBar('Modal', expRatio, Colors.orange.shade600,
                        ReportService.formatRupiah(it.summary.totalExpense)),
                    const SizedBox(height: 3),
                    _miniBar('Omzet', incRatio, Colors.green.shade600,
                        ReportService.formatRupiah(it.summary.totalIncome)),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _miniBar(String label, double ratio, Color color, String textVal) {
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(label, style: const TextStyle(fontSize: 10)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 78,
          child: Text(
            textVal,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 10),
          ),
        ),
      ],
    );
  }

  Widget _line(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(val, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildTxTile(
    BuildContext context,
    PlantingCycle cycle,
    FarmTransaction tx,
  ) {
    final dateStr = DateFormat('dd MMM yyyy').format(tx.txDate);
    final txTitle = tx.isIncome && tx.salesChannel.isNotEmpty
        ? tx.salesChannel
        : tx.category;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: () => _showTxDialog(
              context,
              cycle: cycle,
              isIncome: tx.isIncome,
              existing: tx,
            ),
            leading: CircleAvatar(
              backgroundColor:
                  tx.isIncome ? Colors.green.shade100 : Colors.orange.shade100,
              child: Icon(
                tx.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                color: tx.isIncome
                    ? Colors.green.shade800
                    : Colors.orange.shade800,
              ),
            ),
            title: Text(
              txTitle,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            subtitle: Text(
              '$dateStr'
              '${tx.weightKg > 0 ? ' • ${tx.weightKg.toStringAsFixed(0)} kg' : ''}'
              '${tx.buyerName.isNotEmpty ? ' • Pembeli: ${tx.buyerName}' : ''}'
              '${tx.note.isNotEmpty ? '\n${tx.note}' : ''}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${tx.isIncome ? '+' : '-'}${ReportService.formatRupiah(tx.amountIdr)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: tx.isIncome
                        ? Colors.green.shade800
                        : Colors.orange.shade900,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _showTxDialog(
                    context,
                    cycle: cycle,
                    isIncome: tx.isIncome,
                    existing: tx,
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                  onPressed: () => appState.deleteTransaction(tx.id),
                ),
              ],
            ),
          ),
          if (tx.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: PhotoThumbnailStrip(
                photos: tx.photos,
                title: '$txTitle ($dateStr)',
                size: 68,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showTxDialog(
    BuildContext context, {
    required PlantingCycle cycle,
    required bool isIncome,
    FarmTransaction? existing,
  }) async {
    final isEdit = existing != null;
    final amountCtrl = TextEditingController(
      text: RupiahInputFormatter.formatInitial(existing?.amountIdr),
    );
    final weightCtrl = TextEditingController(
      text: (existing != null && existing.weightKg > 0)
          ? existing.weightKg.toStringAsFixed(0)
          : '',
    );
    final unitPriceInit = (existing != null && existing.weightKg > 0)
        ? (existing.amountIdr / existing.weightKg)
        : 0.0;
    final pricePerKgCtrl = TextEditingController(
      text: unitPriceInit > 0
          ? RupiahInputFormatter.formatInitial(unitPriceInit)
          : '',
    );
    final buyerCtrl = TextEditingController(text: existing?.buyerName ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String category = isIncome
        ? 'Panen Singkong'
        : ((existing != null && _expenseCategories.contains(existing.category))
            ? existing.category
            : _expenseCategories.first);
    String channel =
        (existing != null && _salesChannels.contains(existing.salesChannel))
            ? existing.salesChannel
            : _salesChannels.first;
    DateTime txDate = existing?.txDate ?? DateTime.now();
    List<PhotoAttachment> tempPhotos =
        List<PhotoAttachment>.of(existing?.photos ?? const []);
    String? amountErr;
    String? weightErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void recalcTotalFromPrice() {
            if (!isIncome) return;
            final w =
                double.tryParse(weightCtrl.text.trim().replaceAll(',', '.')) ??
                    0;
            final p = RupiahInputFormatter.parse(pricePerKgCtrl.text);
            if (w > 0 && p > 0) {
              amountCtrl.text =
                  RupiahInputFormatter.formatDigits((w * p).round().toString());
            }
          }

          return AlertDialog(
            title: Text(
              isEdit
                  ? (isIncome ? 'Edit Catatan Panen' : 'Edit Catatan Biaya')
                  : (isIncome ? 'Catat Panen / Penjualan' : 'Catat Biaya'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isIncome)
                    DropdownButtonFormField<String>(
                      key: ValueKey(category),
                      initialValue: category,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kategori Biaya',
                        border: OutlineInputBorder(),
                      ),
                      items: _expenseCategories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => category = v);
                      },
                    )
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey(channel),
                      initialValue: channel,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Jenis Penjualan (Mentah / Keripik / Pakan)',
                        border: OutlineInputBorder(),
                      ),
                      items: _salesChannels
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => channel = v);
                      },
                    ),
                  const SizedBox(height: 10),
                  if (isIncome) ...[
                    TextField(
                      controller: weightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Berat Panen (kg)',
                        errorText: weightErr,
                        errorMaxLines: 2,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setDialogState(recalcTotalFromPrice),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: pricePerKgCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [RupiahInputFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Harga Jual per kg (Rp)',
                        prefixText: 'Rp ',
                        helperText: 'Otomatis menghitung total pemasukan',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setDialogState(recalcTotalFromPrice),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: buyerCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pembeli / Tengkulak (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: InputDecoration(
                      labelText: isIncome
                          ? 'Total Pemasukan / Nilai (Rp)'
                          : 'Nominal Biaya (Rp)',
                      prefixText: 'Rp ',
                      errorText: amountErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal'),
                    subtitle: Text(DateFormat('dd MMM yyyy').format(txDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: txDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => txDate = picked);
                      }
                    },
                  ),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  MultiPhotoEditorField(
                    photos: tempPhotos,
                    label: isIncome
                        ? 'Foto Dokumentasi Panen / Nota Jual'
                        : 'Foto Nota / Bukti Biaya',
                    captionSuggestions: isIncome
                        ? const [
                            'Hasil panen',
                            'Timbangan',
                            'Nota penjualan',
                            'Muat karung',
                          ]
                        : const [
                            'Nota pupuk',
                            'Nota bibit',
                            'Bukti upah',
                            'Struk belanja',
                          ],
                    onChanged: (next) =>
                        setDialogState(() => tempPhotos = next),
                  ),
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
                  final rawAmount = amountCtrl.text.trim();
                  final amount = RupiahInputFormatter.parse(rawAmount);
                  final rawWeight = weightCtrl.text.trim();
                  final weight = rawWeight.isEmpty
                      ? 0.0
                      : double.tryParse(rawWeight.replaceAll(',', '.'));

                  String? aE;
                  String? wE;
                  if (isIncome && (weight == null || weight <= 0)) {
                    wE = 'Berat panen wajib diisi lebih dari 0 kg.';
                  }
                  if (rawAmount.isEmpty || amount <= 0) {
                    aE = 'Nominal rupiah wajib diisi lebih dari 0.';
                  }
                  if (aE != null || wE != null) {
                    setDialogState(() {
                      amountErr = aE;
                      weightErr = wE;
                    });
                    return;
                  }

                  final savedPhotos =
                      await BackupService.persistPhotoAttachments(
                    photos: tempPhotos,
                    subfolder: 'sikong_finance_photos',
                    prefix: isIncome ? 'panen' : 'biaya',
                  );

                  await appState.saveTransaction(
                    existingId: existing?.id,
                    cycleId: cycle.id,
                    type: isIncome ? 'income' : 'expense',
                    category: category,
                    amountIdr: amount,
                    weightKg: isIncome ? (weight ?? 0) : 0,
                    salesChannel: isIncome ? channel : '',
                    buyerName: isIncome ? buyerCtrl.text : '',
                    txDate: txDate,
                    note: noteCtrl.text,
                    photos: savedPhotos,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<({bool includePhotos, String quality})?> _askPdfOptions(
    BuildContext context,
  ) async {
    bool includePhotos = true;
    String quality = 'hemat';
    return showDialog<({bool includePhotos, String quality})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Opsi Ekspor Laporan PDF'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sertakan foto dokumentasi'),
                subtitle: const Text(
                  'Maksimal 6 foto per halaman dengan keterangan',
                  style: TextStyle(fontSize: 12),
                ),
                value: includePhotos,
                onChanged: (v) => setDialogState(() => includePhotos = v),
              ),
              if (includePhotos) ...[
                const SizedBox(height: 8),
                const Text(
                  'Kualitas Foto:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Hemat (Ringan WA)'),
                      selected: quality == 'hemat',
                      onSelected: (_) => setDialogState(() => quality = 'hemat'),
                    ),
                    ChoiceChip(
                      label: const Text('Standar (Lebih Tajam)'),
                      selected: quality == 'standar',
                      onSelected: (_) =>
                          setDialogState(() => quality = 'standar'),
                    ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                (includePhotos: includePhotos, quality: quality),
              ),
              child: const Text('Buat PDF'),
            ),
          ],
        ),
      ),
    );
  }
}
