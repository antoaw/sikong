import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../utils/rupiah_input_formatter.dart';
import '../widgets/photo_gallery_widgets.dart';

class InventoryScreen extends StatelessWidget {
  final AppState appState;

  const InventoryScreen({super.key, required this.appState});

  static const _conditions = [
    'Baik',
    'Cukup / Perlu Perawatan',
    'Rusak Ringan',
    'Rusak Berat',
  ];

  @override
  Widget build(BuildContext context) {
    final items = appState.inventoryItems;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_inventory',
        onPressed: () => _showItemDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Barang'),
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 56,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum ada data inventaris barang.\nTekan "Tambah Barang" untuk mencatat alat & perlengkapan kebun.',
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
                          'Tabel Inventaris Barang (geser ke samping untuk melihat detail)',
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
                            DataColumn(label: Text('Foto')),
                            DataColumn(label: Text('Nama Barang')),
                            DataColumn(label: Text('Kondisi')),
                            DataColumn(label: Text('Jml'), numeric: true),
                            DataColumn(label: Text('Harga'), numeric: true),
                            DataColumn(label: Text('Subtotal'), numeric: true),
                            DataColumn(label: Text('Catatan')),
                            DataColumn(label: Text('Aksi')),
                          ],
                          rows: items.map((item) {
                            final validPhotos = kIsWeb
                                ? item.allPhotos
                                : item.allPhotos
                                    .where((p) => File(p.path).existsSync())
                                    .toList();
                            final hasPhoto = validPhotos.isNotEmpty;
                            return DataRow(
                              cells: [
                                DataCell(
                                  GestureDetector(
                                    onTap: hasPhoto
                                        ? () => PhotoViewerScreen.open(
                                              context,
                                              photos: validPhotos,
                                              title: item.name,
                                            )
                                        : null,
                                    child: hasPhoto
                                        ? Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                child: kIsWeb
                                                    ? Container(
                                                        width: 38,
                                                        height: 38,
                                                        color: Colors
                                                            .green.shade100,
                                                        child: const Icon(
                                                          Icons.photo,
                                                          size: 18,
                                                        ),
                                                      )
                                                    : Image.file(
                                                        File(validPhotos
                                                            .first.path),
                                                        width: 38,
                                                        height: 38,
                                                        fit: BoxFit.cover,
                                                      ),
                                              ),
                                              if (validPhotos.length > 1)
                                                Positioned(
                                                  right: -6,
                                                  top: -4,
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 4,
                                                      vertical: 1,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          Colors.green.shade800,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        8,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '+${validPhotos.length - 1}',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 9,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          )
                                        : const Icon(
                                            Icons.image_not_supported_outlined,
                                            size: 22,
                                            color: Colors.grey,
                                          ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(_conditionBadge(item.condition)),
                                DataCell(Text('${item.quantity}')),
                                DataCell(
                                  Text(
                                    ReportService.formatRupiah(item.priceIdr),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ReportService.formatRupiah(
                                      item.totalPriceIdr,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 160),
                                    child: Text(
                                      item.note.isEmpty ? '-' : item.note,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 2,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit Barang',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                        ),
                                        onPressed: () => _showItemDialog(
                                          context,
                                          existing: item,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus Barang',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 20,
                                          color: Colors.red,
                                        ),
                                        onPressed: () =>
                                            _confirmDelete(context, item),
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
                // Ringkasan Total Harga Inventaris tepat di bawah tabel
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
                              'Total Jenis / Unit (${items.length} jenis)',
                              style: const TextStyle(fontSize: 13),
                            ),
                            Text(
                              '${appState.totalInventoryUnits} unit',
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
                              'TOTAL HARGA INVENTARIS',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              ReportService.formatRupiah(
                                appState.totalInventoryValue,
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
    if (condition.contains('Rusak Berat')) {
      bg = Colors.red.shade100;
    } else if (condition.contains('Rusak')) {
      bg = Colors.orange.shade100;
    } else if (condition.contains('Cukup')) {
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

  Future<void> _showItemDialog(
    BuildContext context, {
    InventoryItem? existing,
  }) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: RupiahInputFormatter.formatInitial(existing?.priceIdr),
    );
    final qtyCtrl = TextEditingController(
      text: existing != null ? existing.quantity.toString() : '1',
    );
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String condition =
        (existing != null && _conditions.contains(existing.condition))
            ? existing.condition
            : _conditions.first;
    List<PhotoAttachment> tempPhotos =
        List<PhotoAttachment>.of(existing?.allPhotos ?? const []);
    String? nameErr;
    String? priceErr;
    String? qtyErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              isEdit ? 'Edit Inventaris Barang' : 'Tambah Inventaris Barang',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nama Barang',
                      hintText: 'mis. Cangkul / Sprayer 16L',
                      errorText: nameErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Harga Satuan (Rp)',
                      prefixText: 'Rp ',
                      errorText: priceErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Jumlah Unit',
                      errorText: qtyErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(condition),
                    initialValue: condition,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kondisi Barang',
                      border: OutlineInputBorder(),
                    ),
                    items: _conditions
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(c, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => condition = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  MultiPhotoEditorField(
                    photos: tempPhotos,
                    label: 'Foto Barang Inventaris',
                    captionSuggestions: const [
                      'Tampak depan',
                      'Kondisi alat',
                      'Nota pembelian',
                      'Detail kerusakan',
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
                  final name = nameCtrl.text.trim();
                  final rawPrice = priceCtrl.text.trim();
                  final price = RupiahInputFormatter.parse(rawPrice);
                  final qty = int.tryParse(qtyCtrl.text.trim());

                  String? nE;
                  String? pE;
                  String? qE;
                  if (name.isEmpty) {
                    nE = 'Nama barang wajib diisi.';
                  }
                  if (rawPrice.isEmpty || price < 0) {
                    pE = 'Harga wajib diisi dan tidak boleh negatif.';
                  }
                  if (qty == null || qty <= 0) {
                    qE = 'Jumlah barang wajib diisi minimal 1.';
                  }
                  if (nE != null || pE != null || qE != null) {
                    setDialogState(() {
                      nameErr = nE;
                      priceErr = pE;
                      qtyErr = qE;
                    });
                    return;
                  }

                  final savedPhotos =
                      await BackupService.persistPhotoAttachments(
                    photos: tempPhotos,
                    subfolder: 'sikong_inventory_photos',
                    prefix: name,
                  );

                  await appState.saveInventoryItem(
                    existingId: existing?.id,
                    name: name,
                    priceIdr: price,
                    quantity: qty!,
                    condition: condition,
                    note: noteCtrl.text,
                    photoPath:
                        savedPhotos.isNotEmpty ? savedPhotos.first.path : null,
                    photos: savedPhotos,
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

  Future<void> _confirmDelete(BuildContext context, InventoryItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Barang Inventaris?'),
        content: Text('Barang "${item.name}" akan dihapus dari inventaris.'),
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
      await appState.deleteInventoryItem(item.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Barang inventaris dihapus.')),
        );
      }
    }
  }
}
