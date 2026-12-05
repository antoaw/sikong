import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';

class FinanceScreen extends StatelessWidget {
  final AppState appState;

  const FinanceScreen({super.key, required this.appState});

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
    'Pakan Ternak (Nilai Setara)',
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
      appBar: AppBar(
        title: const Text('Keuangan & Untung-Rugi'),
        actions: [
          if (cycle != null)
            IconButton(
              tooltip: 'Ekspor CSV Transaksi',
              icon: const Icon(Icons.table_view_outlined),
              onPressed: () async {
                final csv = ReportService.formatCsvTransactions(txList);
                final safeName =
                    cycle.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
                await BackupService.shareFileContent(
                  filename: 'sikong_keuangan_$safeName.csv',
                  content: csv,
                  message: 'Data transaksi keuangan SiKong — ${cycle.name}',
                );
              },
            ),
        ],
      ),
      body: cycle == null || plot == null || farmer == null
          ? const Center(
              child: Text('Buat petak & siklus tanam dulu di Beranda.'),
            )
          : ListView(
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
                        onPressed: () => _showAddTxDialog(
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
                        onPressed: () => _showAddTxDialog(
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
                const SizedBox(height: 16),
                const Text(
                  'Riwayat Transaksi Siklus Ini',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                if (txList.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Belum ada catatan biaya atau hasil panen untuk siklus ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...txList.map((tx) => _buildTxTile(context, tx)),
              ],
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
                  final pdfBytes = await ExportService.generateCycleFinancePdf(
                    farmer: farmer,
                    plot: plot,
                    cycle: cycle,
                    transactions: txList,
                  );
                  final safeCycle =
                      cycle.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
                  await BackupService.shareBinaryFile(
                    filename: 'SiKong_Laporan_$safeCycle.pdf',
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

  Widget _buildTxTile(BuildContext context, FarmTransaction tx) {
    final dateStr = DateFormat('dd MMM yyyy').format(tx.txDate);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              tx.isIncome ? Colors.green.shade100 : Colors.orange.shade100,
          child: Icon(
            tx.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
            color: tx.isIncome ? Colors.green.shade800 : Colors.orange.shade800,
          ),
        ),
        title: Text(
          tx.isIncome && tx.salesChannel.isNotEmpty
              ? tx.salesChannel
              : tx.category,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '$dateStr'
          '${tx.weightKg > 0 ? ' • ${tx.weightKg.toStringAsFixed(0)} kg' : ''}'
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
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: Colors.grey,
              ),
              onPressed: () => appState.deleteTransaction(tx.id),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddTxDialog(
    BuildContext context, {
    required PlantingCycle cycle,
    required bool isIncome,
  }) async {
    final amountCtrl = TextEditingController();
    final weightCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String category = isIncome ? 'Panen Singkong' : _expenseCategories.first;
    String channel = _salesChannels.first;
    DateTime txDate = DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isIncome ? 'Catat Panen / Penjualan' : 'Catat Biaya'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isIncome)
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: const InputDecoration(
                        labelText: 'Kategori Biaya',
                        border: OutlineInputBorder(),
                      ),
                      items: _expenseCategories
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => category = v);
                      },
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: channel,
                      decoration: const InputDecoration(
                        labelText: 'Tujuan / Saluran Panen',
                        border: OutlineInputBorder(),
                      ),
                      items: _salesChannels
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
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
                      decoration: const InputDecoration(
                        labelText: 'Berat Panen (kg)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isIncome
                          ? 'Total Pemasukan / Nilai (Rp)'
                          : 'Nominal Biaya (Rp)',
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
                  final rawAmount = amountCtrl.text
                      .replaceAll('.', '')
                      .replaceAll(',', '')
                      .trim();
                  final amount = double.tryParse(rawAmount) ?? 0;
                  final weight =
                      double.tryParse(weightCtrl.text.replaceAll(',', '.')) ??
                          0;
                  if (amount <= 0 && weight <= 0) return;

                  await appState.addTransaction(
                    cycleId: cycle.id,
                    type: isIncome ? 'income' : 'expense',
                    category: category,
                    amountIdr: amount,
                    weightKg: isIncome ? weight : 0,
                    salesChannel: isIncome ? channel : '',
                    txDate: txDate,
                    note: noteCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }
}
