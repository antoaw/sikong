import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/calculator_service.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/help_action_button.dart';

class PlotsScreen extends StatelessWidget {
  final AppState appState;
  final bool embedded;

  const PlotsScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        return Scaffold(
          appBar: embedded
              ? null
              : AppBar(
                  title: const Text('Kelola Petak & Siklus Tanam'),
                  actions: [
                    ExcelQuickActionButton(
                      appState: appState,
                      type: ImportDataType.petak,
                    ),
                    const HelpActionButton(screenKey: 'petak'),
                  ],
                ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab_plots',
            onPressed: () => _showPlotDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Petak'),
          ),
          body: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CollapsibleGuideBanner(
                  title: 'Cara Kelola Multi-Lahan (Petak) & Siklus Tanam',
                  steps: [
                    'Buat satu Petak untuk tiap lokasi/bidang lahan singkong Anda (mis. Lahan Bukit 0,5 ha, Lahan Sungai 1 ha).',
                    'Di tiap Petak Anda bisa menambah lebih dari 1 Siklus / Musim Tanam — jadwal, bedengan, dan keuangan terpisah rapi.',
                    'Punya banyak lahan sekaligus? Tekan ikon Excel di pojok atas untuk unduh template & impor sekaligus!',
                  ],
                ),
              ),
              Expanded(
                child: appState.plots.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Belum ada petak kebun.\nTekan "Tambah Petak" untuk memulai.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: appState.plots.length,
                  itemBuilder: (context, index) {
                    final plot = appState.plots[index];
                    final plotCycles = appState.cyclesForPlot(plot.id);
                    return _buildPlotCard(context, plot, plotCycles);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlotCard(
    BuildContext context,
    Plot plot,
    List<PlantingCycle> plotCycles,
  ) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.landscape, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    plot.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit Petak',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => _showPlotDialog(context, existing: plot),
                ),
                IconButton(
                  tooltip: 'Hapus Petak',
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: Colors.red,
                  ),
                  onPressed: () => _confirmDeletePlot(context, plot),
                ),
              ],
            ),
            Text(
              'Luas: ${plot.areaHa} ha • pH: ${plot.soilPh?.toStringAsFixed(1) ?? 'Belum diuji'}',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            if (plot.soilType.isNotEmpty)
              Text(
                'Tanah: ${plot.soilType}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Siklus Tanam (${plotCycles.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showCycleDialog(context, plot: plot),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Siklus Baru'),
                ),
              ],
            ),
            if (plotCycles.isEmpty)
              const Text(
                'Belum ada siklus tanam di petak ini.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              )
            else
              ...plotCycles.map((cycle) {
                final isSelected = appState.selectedCycleId == cycle.id;
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.green.shade50
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? Colors.green.shade400
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      '${cycle.name} (${cycle.status.toUpperCase()})',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Tanam: ${dateFmt.format(cycle.plantingDate)} • '
                      '${cycle.variety} • ${cycle.spacingRowCm}x${cycle.spacingColCm} cm',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit Siklus',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () => _showCycleDialog(
                            context,
                            plot: plot,
                            existing: cycle,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus Siklus',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 19,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDeleteCycle(context, cycle),
                        ),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_vert, size: 19),
                          onSelected: (val) async {
                            if (val == 'select') {
                              appState.selectCycle(cycle.id);
                            } else if (val == 'edit') {
                              await _showCycleDialog(
                                context,
                                plot: plot,
                                existing: cycle,
                              );
                            } else if (val == 'toggle_status') {
                              await appState.toggleCycleStatus(cycle);
                            } else if (val == 'regen') {
                              await appState.regenerateSchedule(cycle);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Jadwal tanam diperbarui ulang.'),
                                  ),
                                );
                              }
                            } else if (val == 'delete') {
                              await _confirmDeleteCycle(context, cycle);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'select',
                              child: Text('Jadikan Siklus Aktif'),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Siklus'),
                            ),
                            PopupMenuItem(
                              value: 'toggle_status',
                              child: Text(
                                cycle.status == 'aktif'
                                    ? 'Tandai Sudah Panen'
                                    : 'Aktifkan Kembali',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'regen',
                              child: Text('Buat Ulang Jadwal Otomatis'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Hapus Siklus',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    onTap: () {
                      appState.selectCycle(cycle.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Siklus aktif: ${cycle.name}'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _showPlotDialog(BuildContext context, {Plot? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final areaCtrl = TextEditingController(
      text: existing != null ? existing.areaHa.toString() : '0.5',
    );
    final soilCtrl = TextEditingController(
      text: existing?.soilType ?? 'Tanah kekuningan/kemerahan (dugaan Ultisol)',
    );
    final phCtrl = TextEditingController(
      text: existing?.soilPh != null ? existing!.soilPh.toString() : '',
    );
    final locCtrl = TextEditingController(text: existing?.locationNote ?? '');
    String? nameErr;
    String? areaErr;
    String? phErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Petak Kebun' : 'Edit Petak'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Nama Petak',
                    hintText: 'mis. Petak Bawah',
                    errorText: nameErr,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Luas Lahan (hektar)',
                    helperText: 'Contoh: 0.5 untuk setengah hektar',
                    helperMaxLines: 2,
                    errorText: areaErr,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: soilCtrl,
                  maxLines: 2,
                  minLines: 1,
                  decoration: const InputDecoration(
                    labelText: 'Kondisi / Jenis Tanah',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'pH Tanah (opsional)',
                    helperText: 'Rentang normal 3.5 sampai 8.5 (mis. 5.0)',
                    helperMaxLines: 2,
                    errorText: phErr,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Lokasi',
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
                final name = nameCtrl.text.trim();
                final area =
                    double.tryParse(areaCtrl.text.trim().replaceAll(',', '.'));
                final phText = phCtrl.text.trim();
                final ph = phText.isEmpty
                    ? null
                    : double.tryParse(phText.replaceAll(',', '.'));

                String? nE;
                String? aE;
                String? pE;
                if (name.isEmpty) {
                  nE = 'Nama petak wajib diisi.';
                }
                if (area == null || area <= 0) {
                  aE = 'Luas lahan wajib diisi dan harus lebih dari 0 ha.';
                }
                if (phText.isNotEmpty && (ph == null || ph <= 0 || ph > 14)) {
                  pE = 'pH tanah harus angka antara 1 sampai 14.';
                }
                if (nE != null || aE != null || pE != null) {
                  setDialogState(() {
                    nameErr = nE;
                    areaErr = aE;
                    phErr = pE;
                  });
                  return;
                }

                await appState.savePlot(
                  existingId: existing?.id,
                  name: name,
                  areaHa: area!,
                  soilType: soilCtrl.text,
                  soilPh: ph,
                  locationNote: locCtrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCycleDialog(
    BuildContext context, {
    required Plot plot,
    PlantingCycle? existing,
  }) async {
    final isEdit = existing != null;
    final est = CalculatorService.calculate(areaHa: plot.areaHa);
    final nameCtrl = TextEditingController(
      text: existing?.name ?? 'Musim Tanam ${DateTime.now().year}',
    );
    final varietyCtrl = TextEditingController(
      text: existing?.variety ?? 'Singkong Manis / Lokal',
    );
    final rowCtrl = TextEditingController(
      text: (existing?.spacingRowCm ?? 100).toString(),
    );
    final colCtrl = TextEditingController(
      text: (existing?.spacingColCm ?? 80).toString(),
    );
    final usageCtrl = TextEditingController(
      text: existing?.targetUsage ?? 'Pakan ternak, keripik & jual mentah',
    );
    final deductQtyCtrl =
        TextEditingController(text: est.baseCuttings.toString());
    DateTime plantingDate = existing?.plantingDate ?? DateTime.now();
    String? selectedSeedId;
    bool regenScheduleOnEdit = false;
    String? nameErr;
    String? spacingErr;

    final availableSeeds =
        appState.seedStocks.where((s) => s.quantity > 0).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dateStr = DateFormat('dd MMM yyyy').format(plantingDate);
          return AlertDialog(
            title: Text(
              isEdit
                  ? 'Edit Siklus • ${plot.name}'
                  : 'Siklus Tanam Baru • ${plot.name}',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nama Siklus',
                      hintText: 'mis. MT 1 2026',
                      errorText: nameErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: varietyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Varietas Bibit',
                      helperText:
                          'Catatan: pastikan kecocokan varietas ke PPL setempat (cek PPL).',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rowCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Baris (cm)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: colCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Dalam Baris (cm)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (spacingErr != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        spacingErr!,
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal Tanam (H0)'),
                    subtitle: Text(dateStr),
                    trailing: const Icon(Icons.calendar_month),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: plantingDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => plantingDate = picked);
                      }
                    },
                  ),
                  TextField(
                    controller: usageCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tujuan Hasil Panen',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: regenScheduleOnEdit,
                      title: const Text(
                        'Perbarui ulang jadwal otomatis sesuai tanggal tanam baru',
                        style: TextStyle(fontSize: 12),
                      ),
                      onChanged: (v) =>
                          setDialogState(() => regenScheduleOnEdit = v ?? false),
                    ),
                  ] else if (availableSeeds.isNotEmpty) ...[
                    const Divider(height: 20),
                    DropdownButtonFormField<String?>(
                      key: ValueKey(selectedSeedId),
                      initialValue: selectedSeedId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Potong dari Stok Bibit (opsional)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Tidak memotong stok bibit'),
                        ),
                        ...availableSeeds.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text(
                              '${s.seedType} (stok: ${s.quantity})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setDialogState(() {
                          selectedSeedId = v;
                          if (v != null) {
                            final found = availableSeeds
                                .firstWhere((s) => s.id == v);
                            varietyCtrl.text = found.seedType;
                          }
                        });
                      },
                    ),
                    if (selectedSeedId != null) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: deductQtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Jumlah Bibit yang Dipakai (stek)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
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
                  final rowVal = int.tryParse(rowCtrl.text.trim());
                  final colVal = int.tryParse(colCtrl.text.trim());
                  String? nE;
                  String? sE;
                  if (nameCtrl.text.trim().isEmpty) {
                    nE = 'Nama siklus wajib diisi.';
                  }
                  if (rowVal == null || rowVal <= 10 || colVal == null || colVal <= 10) {
                    sE = 'Jarak tanam harus lebih dari 10 cm (mis. 100 x 80 cm).';
                  }
                  if (nE != null || sE != null) {
                    setDialogState(() {
                      nameErr = nE;
                      spacingErr = sE;
                    });
                    return;
                  }
                  if (existing != null) {
                    await appState.updateCycleDetails(
                      existing: existing,
                      areaHa: plot.areaHa,
                      name: nameCtrl.text,
                      variety: varietyCtrl.text,
                      spacingRowCm: rowVal!,
                      spacingColCm: colVal!,
                      plantingDate: plantingDate,
                      targetUsage: usageCtrl.text,
                      regenerateSchedule: regenScheduleOnEdit,
                    );
                  } else {
                    final deductQty =
                        int.tryParse(deductQtyCtrl.text.trim()) ?? 0;
                    await appState.createCycle(
                      plot: plot,
                      name: nameCtrl.text,
                      variety: varietyCtrl.text,
                      spacingRowCm: rowVal!,
                      spacingColCm: colVal!,
                      plantingDate: plantingDate,
                      targetUsage: usageCtrl.text,
                      deductSeedStockId: selectedSeedId,
                      deductSeedQty: selectedSeedId != null && deductQty > 0
                          ? deductQty
                          : 0,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Simpan Perubahan' : 'Buat & Jadwalkan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteCycle(
    BuildContext context,
    PlantingCycle cycle,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Siklus Tanam?'),
        content: Text(
          'Siklus "${cycle.name}" beserta jadwal di dalamnya akan dihapus.',
        ),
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
    if (confirm == true) {
      await appState.deleteCycle(cycle.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Siklus "${cycle.name}" berhasil dihapus.')),
        );
      }
    }
  }

  Future<void> _confirmDeletePlot(BuildContext context, Plot plot) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Petak?'),
        content: Text(
          'Petak "${plot.name}" beserta siklus tanam di dalamnya akan disembunyikan/dihapus.',
        ),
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
    if (confirm == true) {
      await appState.deletePlot(plot.id);
    }
  }
}
