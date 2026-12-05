import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';

class SeedsScreen extends StatelessWidget {
  final AppState appState;

  const SeedsScreen({super.key, required this.appState});

  static const _conditions = [
    'Sangat Baik (Sehat)',
    'Baik',
    'Kurang Segar',
    'Rusak / Tidak Layak',
  ];

  @override
  Widget build(BuildContext context) {
    final seeds = appState.seedStocks;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_seeds',
        onPressed: () => _showSeedDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Bibit'),
      ),
      body: seeds.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.grass_outlined,
                      size: 56,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum ada data jenis bibit.\nTekan "Tambah Bibit" untuk mencatat stok stek singkong Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
              children: [
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
                        child: Text(
                          'Tabel Stok Jenis Bibit (geser ke samping untuk detail)',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 16,
                          headingRowColor: WidgetStateProperty.all(
                            Colors.green.shade50,
                          ),
                          columns: const [
                            DataColumn(label: Text('Jenis Bibit')),
                            DataColumn(label: Text('Jumlah'), numeric: true),
                            DataColumn(label: Text('Asal Bibit')),
                            DataColumn(label: Text('Harga/Bibit'), numeric: true),
                            DataColumn(label: Text('Total'), numeric: true),
                            DataColumn(label: Text('Kondisi')),
                            DataColumn(label: Text('Aksi')),
                          ],
                          rows: seeds.map((stock) {
                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    stock.seedType,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(Text('${stock.quantity}')),
                                DataCell(
                                  Text(stock.origin.isEmpty ? '-' : stock.origin),
                                ),
                                DataCell(
                                  Text(
                                    ReportService.formatRupiah(stock.priceIdr),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ReportService.formatRupiah(
                                      stock.totalPriceIdr,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                DataCell(_conditionBadge(stock.condition)),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit Bibit',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                        ),
                                        onPressed: () => _showSeedDialog(
                                          context,
                                          existing: stock,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus Bibit',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 20,
                                          color: Colors.red,
                                        ),
                                        onPressed: () =>
                                            _confirmDelete(context, stock),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  color: Colors.green.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.green.shade300),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Stok Bibit (${seeds.length} jenis)',
                              style: const TextStyle(fontSize: 13),
                            ),
                            Text(
                              '${appState.totalSeedQuantity} stek/bibit',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL NILAI BIBIT',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              ReportService.formatRupiah(
                                appState.totalSeedValue,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Colors.green.shade900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _conditionBadge(String condition) {
    Color bg = Colors.green.shade100;
    if (condition.contains('Rusak')) {
      bg = Colors.red.shade100;
    } else if (condition.contains('Kurang')) {
      bg = Colors.amber.shade100;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(condition, style: const TextStyle(fontSize: 11)),
    );
  }

  Future<void> _showSeedDialog(
    BuildContext context, {
    SeedStock? existing,
  }) async {
    final isEdit = existing != null;
    final typeCtrl = TextEditingController(text: existing?.seedType ?? '');
    final qtyCtrl = TextEditingController(
      text: existing != null ? existing.quantity.toString() : '100',
    );
    final originCtrl = TextEditingController(text: existing?.origin ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.priceIdr.round().toString() : '',
    );
    String condition =
        (existing != null && _conditions.contains(existing.condition))
            ? existing.condition
            : _conditions.first;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isEdit ? 'Edit Jenis Bibit' : 'Tambah Jenis Bibit'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: typeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Bibit (mis. Singkong Mentega / UJ-5)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Jumlah Bibit',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Harga / Bibit (Rp)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: originCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Asal Bibit (mis. Kebun Sendiri / Kutai Barat)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(condition),
                    initialValue: condition,
                    decoration: const InputDecoration(
                      labelText: 'Kondisi Bibit',
                      border: OutlineInputBorder(),
                    ),
                    items: _conditions
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => condition = v);
                    },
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
                  final seedType = typeCtrl.text.trim();
                  if (seedType.isEmpty) return;
                  final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                  final cleanPrice = priceCtrl.text
                      .replaceAll('.', '')
                      .replaceAll(',', '')
                      .trim();
                  final price = double.tryParse(cleanPrice) ?? 0;

                  await appState.saveSeedStock(
                    existingId: existing?.id,
                    seedType: seedType,
                    quantity: qty < 0 ? 0 : qty,
                    origin: originCtrl.text,
                    priceIdr: price < 0 ? 0 : price,
                    condition: condition,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Simpan' : 'Tambah'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, SeedStock stock) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Data Bibit?'),
        content: Text('Jenis bibit "${stock.seedType}" akan dihapus.'),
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
      await appState.deleteSeedStock(stock.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data jenis bibit dihapus.')),
        );
      }
    }
  }
}
