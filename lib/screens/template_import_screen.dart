import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/backup_service.dart';
import '../services/data_import_service.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/help_action_button.dart';

/// Layar Template Excel & Impor Data (Fase 14) - 100% offline.
class TemplateImportScreen extends StatefulWidget {
  final AppState appState;

  const TemplateImportScreen({super.key, required this.appState});

  @override
  State<TemplateImportScreen> createState() => _TemplateImportScreenState();
}

class _TemplateImportScreenState extends State<TemplateImportScreen> {
  bool _busy = false;

  Future<void> _downloadTemplate(ImportDataType type) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final spec = ExcelTemplateService.specFor(type);
      final bytes = ExcelTemplateService.generateTemplateXlsx(type);
      await BackupService.shareBinaryFile(
        filename: spec.fileName,
        bytes: bytes,
        message: 'Template Excel SiKong (${spec.title}). Isi di sheet Data lalu impor kembali ke SiKong.',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat template: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndImport(ImportDataType type) async {
    if (_busy) return;
    final cycleId = widget.appState.activeCycle?.id ?? '';
    if ((type == ImportDataType.transaksi ||
            type == ImportDataType.bedengan ||
            type == ImportDataType.panen) &&
        cycleId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buat minimal 1 petak dan siklus tanam aktif terlebih dahulu sebelum mengimpor data ini.',
          ),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) {
        return;
      }

      final file = picked.files.first;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null && !kIsWeb) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File tidak dapat dibaca atau kosong.')),
        );
        return;
      }

      final preview = DataImportService.parseAndValidate(
        type: type,
        bytes: bytes,
        fileName: file.name,
        activeCycleId: cycleId,
        existingInventory: widget.appState.inventoryItems,
        existingSeeds: widget.appState.seedStocks,
        existingTransactions: widget.appState.allTransactions,
        existingBeds: widget.appState.allBeds,
      );

      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => _ImportPreviewScreen(
            appState: widget.appState,
            preview: preview,
            sourceFileName: file.name,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'File tidak sesuai format template (.xlsx / .csv): $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoLastImport() async {
    final undo = widget.appState.lastImportUndo;
    if (undo == null) return;
    final label = (undo['label'] as String?) ?? 'Data';
    final count = (undo['count'] as num?)?.toInt() ?? 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Impor Terakhir?'),
        content: Text(
          'Hapus $count baris hasil impor terakhir ($label)? Data lama sebelum impor tetap aman.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan Impor'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removed = await widget.appState.undoLastImport();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Impor terakhir dibatalkan ($removed baris dihapus).'),
      ),
    );
  }

  IconData _iconFor(ImportDataType t) {
    switch (t) {
      case ImportDataType.inventaris:
        return Icons.handyman_outlined;
      case ImportDataType.bibit:
        return Icons.grass_outlined;
      case ImportDataType.transaksi:
        return Icons.account_balance_wallet_outlined;
      case ImportDataType.bedengan:
        return Icons.grid_view_outlined;
      case ImportDataType.panen:
        return Icons.agriculture_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final undo = widget.appState.lastImportUndo;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Template dan Impor Data'),
            actions: const [
              HelpActionButton(screenKey: 'impor'),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Text(
                  'Punya catatan di buku atau Excel? Unduh template resmi (.xlsx) berisi petunjuk, contoh, dan pilihan dropdown. Setelah diisi, impor file .xlsx atau .csv secara offline (hanya teks dan angka, tanpa foto).',
                  style: TextStyle(fontSize: 15, height: 1.4),
                ),
              ),
              if (undo != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: Colors.amber.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.history, color: Colors.orange.shade900),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Impor terakhir: ${undo['label']} (${undo['count']} baris)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade800,
                              side: BorderSide(color: Colors.red.shade300),
                            ),
                            onPressed: _undoLastImport,
                            icon: const Icon(Icons.undo),
                            label: const Text(
                              'Batalkan Impor Terakhir',
                              style: TextStyle(fontSize: 15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ...ImportDataType.values.map((type) {
                final spec = ExcelTemplateService.specFor(type);
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.green.shade100,
                              child: Icon(
                                _iconFor(type),
                                color: Colors.green.shade900,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    spec.title,
                                    style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    spec.subtitle,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                ),
                                onPressed:
                                    _busy ? null : () => _downloadTemplate(type),
                                icon: const Icon(Icons.download_outlined),
                                label: const Text('Unduh Template'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                ),
                                onPressed:
                                    _busy ? null : () => _pickAndImport(type),
                                icon: const Icon(Icons.upload_file_outlined),
                                label: const Text('Impor Data'),
                              ),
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
        );
      },
    );
  }
}

class _ImportPreviewScreen extends StatefulWidget {
  final AppState appState;
  final ImportPreviewResult preview;
  final String sourceFileName;

  const _ImportPreviewScreen({
    required this.appState,
    required this.preview,
    required this.sourceFileName,
  });

  @override
  State<_ImportPreviewScreen> createState() => _ImportPreviewScreenState();
}

class _ImportPreviewScreenState extends State<_ImportPreviewScreen> {
  bool _skipDuplicates = true;
  bool _saving = false;

  List<ParsedImportRow> get _rowsToImport => widget.preview.validRows
      .where((r) => !(_skipDuplicates && r.isDuplicate))
      .toList();

  Future<void> _downloadErrorExcel() async {
    final spec = ExcelTemplateService.specFor(widget.preview.type);
    final bytes = ExcelTemplateService.generateErrorReportXlsx(
      title: spec.title,
      headers: widget.preview.headers,
      errors: widget.preview.errorRows
          .map(
            (e) => (
              rowNumber: e.rowNumber,
              rawValues: e.rawValues,
              reason: e.errorReason ?? 'Data tidak valid',
            ),
          )
          .toList(),
    );
    final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
    await BackupService.shareBinaryFile(
      filename: 'Error_Impor_SiKong_${spec.type.name}_$stamp.xlsx',
      bytes: bytes,
      message: 'Daftar baris bermasalah saat impor ${spec.title}.',
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  Future<void> _commitImport() async {
    final toSave = _rowsToImport;
    if (toSave.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final spec = ExcelTemplateService.specFor(widget.preview.type);
      final dbRows = toSave.map((r) => r.dbRow!).toList();
      final count = await widget.appState.commitAtomicImport(
        table: spec.dbTable,
        label: spec.title,
        rows: dbRows,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil mengimpor $count baris ${spec.title}. Ringkasan sudah diperbarui.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impor dibatalkan karena kesalahan penyimpanan (tidak ada data setengah masuk): $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = ExcelTemplateService.specFor(widget.preview.type);
    final toImportCount = _rowsToImport.length;

    return Scaffold(
      appBar: AppBar(title: Text('Pratinjau Impor ${spec.title}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'File: ${widget.sourceFileName}',
            style: const TextStyle(fontSize: 14, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CountCard(
                  label: 'Baris Valid',
                  count: widget.preview.validRows.length,
                  color: Colors.green.shade700,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CountCard(
                  label: 'Bermasalah',
                  count: widget.preview.errorRows.length,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CountCard(
                  label: 'Data Ganda',
                  count: widget.preview.duplicateCount,
                  color: Colors.orange.shade800,
                ),
              ),
            ],
          ),
          if (widget.preview.skippedExampleCount > 0 ||
              widget.preview.skippedEmptyCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Otomatis dilewati: ${widget.preview.skippedExampleCount} baris CONTOH, ${widget.preview.skippedEmptyCount} baris kosong.',
              style: const TextStyle(fontSize: 13.5, color: Colors.black54),
            ),
          ],
          if (widget.preview.duplicateCount > 0) ...[
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              tileColor: Colors.amber.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              title: const Text(
                'Lewati data ganda (Disarankan)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'Matikan jika Anda tetap ingin memasukkan baris yang mirip dengan data lama.',
              ),
              value: _skipDuplicates,
              onChanged: (v) => setState(() => _skipDuplicates = v),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: (toImportCount == 0 || _saving) ? null : _commitImport,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text('Impor yang valid saja ($toImportCount)'),
              ),
              if (widget.preview.errorRows.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: Colors.red.shade800,
                  ),
                  onPressed: _downloadErrorExcel,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Unduh daftar error'),
                ),
            ],
          ),
          if (widget.preview.errorRows.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Baris Bermasalah (${widget.preview.errorRows.length})',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade800,
              ),
            ),
            const SizedBox(height: 6),
            ...widget.preview.errorRows.map(
              (err) => Card(
                color: Colors.red.shade50,
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  leading: Icon(Icons.error_outline, color: Colors.red.shade800),
                  title: Text(
                    err.errorReason ?? 'Data tidak valid',
                    style: const TextStyle(fontSize: 14.5),
                  ),
                  subtitle: Text(err.rawValues.join(' | ')),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Pratinjau Data Valid (${widget.preview.validRows.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (widget.preview.validRows.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Belum ada baris valid yang bisa diimpor. Perbaiki file lalu coba lagi.',
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('Baris')),
                  const DataColumn(label: Text('Status')),
                  ...widget.preview.headers.map(
                    (h) => DataColumn(label: Text(h)),
                  ),
                ],
                rows: widget.preview.validRows.take(50).map((r) {
                  final skippedDup = _skipDuplicates && r.isDuplicate;
                  return DataRow(
                    cells: [
                      DataCell(Text('${r.rowNumber}')),
                      DataCell(
                        Text(
                          r.isDuplicate
                              ? (skippedDup ? 'Ganda (Lewati)' : 'Ganda (Impor)')
                              : 'Siap',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: r.isDuplicate
                                ? Colors.orange.shade900
                                : Colors.green.shade800,
                          ),
                        ),
                      ),
                      ...List.generate(
                        widget.preview.headers.length,
                        (c) => DataCell(
                          Text(c < r.rawValues.length ? r.rawValues[c] : ''),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountCard({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
