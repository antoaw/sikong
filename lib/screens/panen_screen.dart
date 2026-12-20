import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/excel_template_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../utils/rupiah_input_formatter.dart';
import '../widgets/active_plot_banner.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';

/// Layar khusus pencatatan dan riwayat Panen (Tab Panen di menu Uang).
/// Pemasukan panen otomatis masuk ke Keuangan dan memperbarui ringkasan Beranda.
class PanenScreen extends StatelessWidget {
  final AppState appState;
  final bool embedded;

  const PanenScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  static const _salesTypes = [
    'Jual Mentah (Tengkulak)',
    'Jual Mentah (Eceran)',
    'Olahan Keripik',
    'Pakan Ternak / Silase',
    'Lainnya',
  ];

  @override
  Widget build(BuildContext context) {
    final cycle = appState.activeCycle;
    final harvestTx = cycle == null
        ? <FarmTransaction>[]
        : appState
            .transactionsForCycle(cycle.id)
            .where((t) => t.isIncome)
            .toList();

    final totalKg = harvestTx.fold<double>(0, (s, t) => s + t.weightKg);
    final totalIncome = harvestTx.fold<double>(0, (s, t) => s + t.amountIdr);
    final avgPrice = totalKg > 0 ? totalIncome / totalKg : 0.0;
    final dateFmt = DateFormat('dd MMM yyyy', 'id_ID');

    return Scaffold(
      appBar: embedded
          ? null
          : AppBar(
              title: const Text('Catatan Panen'),
              actions: [
                ExcelQuickActionButton(
                  appState: appState,
                  type: ImportDataType.panen,
                ),
                const HelpActionButton(screenKey: 'panen'),
              ],
            ),
      floatingActionButton: cycle == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab_panen',
              onPressed: () => _showHarvestDialog(context, cycle: cycle),
              icon: const Icon(Icons.agriculture),
              label: const Text('Catat Panen'),
            ),
      body: cycle == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada siklus tanam aktif. Buat petak dan siklus tanam dulu di menu Kebun > Petak.',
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
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              children: [
                Card(
                  color: Colors.green.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan Panen — ${cycle.name}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade900,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _HarvestStat(
                                label: 'Total Panen',
                                value: '${totalKg.toStringAsFixed(0)} kg',
                              ),
                            ),
                            Expanded(
                              child: _HarvestStat(
                                label: 'Total Omzet',
                                value: ReportService.formatRupiah(totalIncome),
                              ),
                            ),
                            Expanded(
                              child: _HarvestStat(
                                label: 'Rata-rata/kg',
                                value: totalKg > 0
                                    ? ReportService.formatRupiah(avgPrice)
                                    : '-',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (harvestTx.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.agriculture_outlined,
                            size: 52,
                            color: Colors.green.shade400,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Belum ada catatan panen di siklus ini.\nTekan "Catat Panen" untuk memasukkan berat panen dan harga jual.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 15, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...harvestTx.map((tx) {
                    final unitPrice =
                        tx.weightKg > 0 ? tx.amountIdr / tx.weightKg : 0.0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tx.salesChannel.isNotEmpty
                                        ? tx.salesChannel
                                        : tx.category,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  ReportService.formatRupiah(tx.amountIdr),
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${dateFmt.format(tx.txDate)}'
                              '${tx.weightKg > 0 ? ' • ${tx.weightKg.toStringAsFixed(1)} kg (${ReportService.formatRupiah(unitPrice)}/kg)' : ''}'
                              '${tx.buyerName.isNotEmpty ? '\nPembeli: ${tx.buyerName}' : ''}'
                              '${tx.note.isNotEmpty ? '\nCatatan: ${tx.note}' : ''}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                            if (tx.photos.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              PhotoThumbnailStrip(
                                photos: tx.photos,
                                title: 'Foto Panen',
                                size: 68,
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _showHarvestDialog(
                                    context,
                                    cycle: cycle,
                                    existing: tx,
                                  ),
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  label: const Text('Ubah'),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                  ),
                                  onPressed: () =>
                                      appState.deleteTransaction(tx.id),
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  label: const Text('Hapus'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showHarvestDialog(
    BuildContext context, {
    required PlantingCycle cycle,
    FarmTransaction? existing,
  }) async {
    final weightCtrl = TextEditingController(
      text: existing != null && existing.weightKg > 0
          ? existing.weightKg.toStringAsFixed(0)
          : '',
    );
    final initUnitPrice = existing != null && existing.weightKg > 0
        ? (existing.amountIdr / existing.weightKg).round()
        : 2000;
    final priceCtrl = TextEditingController(
      text: RupiahInputFormatter.formatDigits(initUnitPrice.toString()),
    );
    final totalCtrl = TextEditingController(
      text: existing != null
          ? RupiahInputFormatter.formatDigits(
              existing.amountIdr.round().toString(),
            )
          : '',
    );
    final buyerCtrl = TextEditingController(text: existing?.buyerName ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    var txDate = existing?.txDate ?? DateTime.now();
    var channel = existing != null && _salesTypes.contains(existing.salesChannel)
        ? existing.salesChannel
        : _salesTypes.first;
    var photos = List<PhotoAttachment>.from(existing?.photos ?? const []);
    String? errMsg;

    void recomputeTotal() {
      final kg = double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? 0;
      final unit = RupiahInputFormatter.parse(priceCtrl.text);
      if (kg > 0 && unit > 0) {
        totalCtrl.text =
            RupiahInputFormatter.formatDigits((kg * unit).round().toString());
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Catat Hasil Panen' : 'Edit Panen'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: weightCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Berat Panen (kg) *',
                    hintText: 'Contoh: 500',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setD(recomputeTotal),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Harga Jual per kg (Rp) *',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setD(recomputeTotal),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: totalCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Total Pemasukan (Rp) *',
                    prefixText: 'Rp ',
                    helperText: 'Otomatis masuk ke Keuangan & Beranda',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey('panen_ch_$channel'),
                  initialValue: channel,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Jenis Penjualan',
                    border: OutlineInputBorder(),
                  ),
                  items: _salesTypes
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => channel = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: buyerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Pembeli / Tengkulak (Opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: txDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setD(() => txDate = picked);
                  },
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    'Tanggal Panen: ${DateFormat('dd/MM/yyyy').format(txDate)}',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (Opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                MultiPhotoEditorField(
                  label: 'Foto Hasil Panen / Nota',
                  photos: photos,
                  onChanged: (next) => setD(() => photos = next),
                ),
                if (errMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errMsg!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 13),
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
                final kg =
                    double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? -1;
                final total = RupiahInputFormatter.parse(totalCtrl.text);
                if (kg <= 0) {
                  setD(() => errMsg = 'Berat panen (kg) harus lebih dari 0.');
                  return;
                }
                if (total <= 0) {
                  setD(() => errMsg = 'Total pemasukan (Rp) harus lebih dari 0.');
                  return;
                }
                final savedPhotos = await BackupService.persistPhotoAttachments(
                  photos: photos,
                  subfolder: 'sikong_finance_photos',
                  prefix: 'panen',
                );
                await appState.saveTransaction(
                  existingId: existing?.id,
                  cycleId: cycle.id,
                  type: 'income',
                  category: 'Penjualan Panen',
                  amountIdr: total,
                  weightKg: kg,
                  salesChannel: channel,
                  buyerName: buyerCtrl.text,
                  txDate: txDate,
                  note: noteCtrl.text,
                  photos: savedPhotos,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan Panen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HarvestStat extends StatelessWidget {
  final String label;
  final String value;

  const _HarvestStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
