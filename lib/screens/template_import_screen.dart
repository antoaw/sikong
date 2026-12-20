import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/backup_service.dart';
import '../services/data_import_service.dart';
import '../services/excel_template_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/help_action_button.dart';

/// Helper publik yang dapat dipanggil dari `TemplateImportScreen` maupun tombol pintasan
/// `ExcelQuickActionButton` di tiap layar utama.
class ExcelImportFlowHelper {
  ExcelImportFlowHelper._();

  static Future<void> downloadTemplate(
    BuildContext context,
    ImportDataType type,
  ) async {
    try {
      final spec = ExcelTemplateService.specFor(type);
      final bytes = ExcelTemplateService.generateTemplateXlsx(type);
      await BackupService.shareBinaryFile(
        filename: spec.fileName,
        bytes: bytes,
        message:
            'Template Excel UbiTrack (${spec.title}). Isi di sheet Data lalu impor kembali ke UbiTrack.',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (context.mounted && !kIsWeb && Platform.isWindows) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Template ${spec.fileName} disimpan ke folder Downloads.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat template: $e')),
      );
    }
  }

  static Future<void> downloadAllTemplatesZip(BuildContext context) async {
    try {
      final bytes = ExcelTemplateService.generateAllTemplatesZip();
      await BackupService.shareBinaryFile(
        filename: 'Semua_Template_UbiTrack.zip',
        bytes: bytes,
        message:
            'Paket lengkap 12 Template Excel UbiTrack (siap isi untuk HP & Laptop).',
        mimeType: 'application/zip',
      );
      if (context.mounted && !kIsWeb && Platform.isWindows) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Semua_Template_UbiTrack.zip disimpan ke folder Downloads.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat paket ZIP template: $e')),
      );
    }
  }

  static Future<void> pickAndImport(
    BuildContext context, {
    required AppState appState,
    required ImportDataType type,
  }) async {
    final spec = ExcelTemplateService.specFor(type);
    final cycleId = appState.activeCycle?.id ?? '';
    final needsActiveCycle = type == ImportDataType.transaksi ||
        type == ImportDataType.bedengan ||
        type == ImportDataType.panen ||
        type == ImportDataType.jadwal ||
        type == ImportDataType.hama;

    if (needsActiveCycle && cycleId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buat minimal 1 petak dan siklus tanam aktif terlebih dahulu (atau impor template Petak & Siklus dulu).',
          ),
        ),
      );
      return;
    }

    try {
      final allowed = spec.supportsPhotoZip
          ? const ['xlsx', 'csv', 'zip']
          : const ['xlsx', 'csv'];
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowed,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null && !kIsWeb) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File tidak dapat dibaca atau kosong.')),
        );
        return;
      }

      if (type == ImportDataType.kalkulator) {
        final batch = DataImportService.parseCalculatorScenarios(
          bytes: bytes,
          fileName: file.name,
        );
        if (!context.mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => _CalculatorBatchPreviewScreen(
              sourceFileName: file.name,
              rows: batch.rows,
              errors: batch.errors,
              skippedExamples: batch.skippedExamples,
            ),
          ),
        );
        return;
      }

      if (type == ImportDataType.simulasiOlahan) {
        final batch = DataImportService.parseBusinessScenarios(
          bytes: bytes,
          fileName: file.name,
        );
        if (!context.mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => _BusinessBatchPreviewScreen(
              sourceFileName: file.name,
              rows: batch.rows,
              errors: batch.errors,
              skippedExamples: batch.skippedExamples,
            ),
          ),
        );
        return;
      }

      final preview = DataImportService.parseAndValidate(
        type: type,
        bytes: bytes,
        fileName: file.name,
        activeCycleId: cycleId,
        farmerId: appState.farmer?.id ?? 'farmer-default',
        existingPlots: appState.plots,
        existingCycles: appState.cycles,
        existingInventory: appState.inventoryItems,
        existingSeeds: appState.seedStocks,
        existingTransactions: appState.transactions,
        existingBeds: appState.beds,
        existingTasks: appState.tasks,
        existingBuyerPrices: appState.buyerPrices,
        existingGroupMembers: appState.groupMembers,
        existingPestLogs: appState.pestLogs,
      );

      if (!context.mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => _ImportPreviewScreen(
            appState: appState,
            preview: preview,
            sourceFileName: file.name,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'File tidak sesuai format template (.xlsx / .csv / .zip): $e',
          ),
        ),
      );
    }
  }
}

/// Layar Template Excel & Impor Data lengkap (12 jenis data + paket ZIP semua template + ZIP foto).
class TemplateImportScreen extends StatefulWidget {
  final AppState appState;

  const TemplateImportScreen({super.key, required this.appState});

  @override
  State<TemplateImportScreen> createState() => _TemplateImportScreenState();
}

class _TemplateImportScreenState extends State<TemplateImportScreen> {
  bool _busy = false;

  Future<void> _runBusy(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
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
          'Hapus $count data hasil impor terakhir ($label)? Data lama sebelum impor tetap aman.',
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
        content: Text('Impor terakhir dibatalkan ($removed data dihapus).'),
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
      case ImportDataType.jadwal:
        return Icons.event_note_outlined;
      case ImportDataType.petak:
        return Icons.landscape_outlined;
      case ImportDataType.hargaPembeli:
        return Icons.storefront_outlined;
      case ImportDataType.kelompokTani:
        return Icons.groups_outlined;
      case ImportDataType.hama:
        return Icons.bug_report_outlined;
      case ImportDataType.kalkulator:
        return Icons.calculate_outlined;
      case ImportDataType.simulasiOlahan:
        return Icons.analytics_outlined;
    }
  }

  Widget _buildTypeCard(ImportDataType type) {
    final spec = ExcelTemplateService.specFor(type);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: spec.isSimulationBatch
                      ? Colors.indigo.shade50
                      : Colors.green.shade100,
                  child: Icon(
                    _iconFor(type),
                    color: spec.isSimulationBatch
                        ? Colors.indigo.shade800
                        : Colors.green.shade900,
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
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        spec.subtitle,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (spec.supportsPhotoZip) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.folder_zip_outlined, size: 15),
                    label: const Text(
                      'Dukung .zip (Excel + Banyak Foto & Keterangan)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    backgroundColor: Colors.blue.shade50,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    onPressed: _busy
                        ? null
                        : () => _runBusy(
                              () => ExcelImportFlowHelper.downloadTemplate(
                                context,
                                type,
                              ),
                            ),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Unduh Template'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    onPressed: _busy
                        ? null
                        : () => _runBusy(
                              () => ExcelImportFlowHelper.pickAndImport(
                                context,
                                appState: widget.appState,
                                type: type,
                              ),
                            ),
                    icon: const Icon(Icons.upload_file_outlined, size: 18),
                    label: Text(
                      spec.isSimulationBatch ? 'Impor & Hitung' : 'Impor Data',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final undo = widget.appState.lastImportUndo;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Template & Impor Excel'),
            actions: const [
              HelpActionButton(screenKey: 'impor'),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              const CollapsibleGuideBanner(
                title: 'Cara Pakai Template & Impor Excel / ZIP (+ Foto)',
                steps: [
                  'Unduh template (.xlsx) satuan atau tekan "Unduh Semua 12 Template (.zip)" sekaligus.',
                  'Isi data di sheet "Data" mulai baris ke-4. Baris bertanda "CONTOH" otomatis dilewati.',
                  'Untuk impor beserta banyak foto (Hama, Bedengan, Inventaris, Transaksi, Panen): isi nama file foto (pisahkan ;) lalu kemas Excel + foto jadi 1 file .zip.',
                ],
                tip:
                    'Anda bisa memasukkan data dummy lewat Excel untuk menguji tampilan Laporan PDF & Excel sebelum memakai data asli, lalu hapus lewat Pengaturan > Hapus Data Uji.',
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade800,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _runBusy(
                            () => ExcelImportFlowHelper.downloadAllTemplatesZip(
                              context,
                            ),
                          ),
                  icon: const Icon(Icons.folder_zip_outlined),
                  label: const Text(
                    'Unduh Semua 12 Template (.zip)',
                    style: TextStyle(fontSize: 15.5),
                  ),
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
                                'Impor terakhir: ${undo['label']} (${undo['count']} data)',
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
                          height: 46,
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
              const SizedBox(height: 16),
              const _GroupTitle('1. Kebun, Multi-Lahan & Hama'),
              _buildTypeCard(ImportDataType.petak),
              _buildTypeCard(ImportDataType.jadwal),
              _buildTypeCard(ImportDataType.bedengan),
              _buildTypeCard(ImportDataType.hama),
              const SizedBox(height: 10),
              const _GroupTitle('2. Keuangan, Panen, Aset & Kelompok Tani'),
              _buildTypeCard(ImportDataType.transaksi),
              _buildTypeCard(ImportDataType.panen),
              _buildTypeCard(ImportDataType.inventaris),
              _buildTypeCard(ImportDataType.bibit),
              _buildTypeCard(ImportDataType.hargaPembeli),
              _buildTypeCard(ImportDataType.kelompokTani),
              const SizedBox(height: 10),
              const _GroupTitle('3. Simulasi Multi-Skenario (Tanpa Ketik Ulang)'),
              _buildTypeCard(ImportDataType.kalkulator),
              _buildTypeCard(ImportDataType.simulasiOlahan),
            ],
          ),
        );
      },
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String text;
  const _GroupTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: Colors.green.shade900,
        ),
      ),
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
      filename: 'Error_Impor_UbiTrack_${spec.type.name}_$stamp.xlsx',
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
      int count;

      if (widget.preview.type == ImportDataType.petak) {
        final combined = <String, List<Map<String, dynamic>>>{};
        for (final r in toSave) {
          for (final kv in r.extraTableRows.entries) {
            combined.putIfAbsent(kv.key, () => []).addAll(kv.value);
          }
        }
        count = await widget.appState.commitMultiTableImport(
          label: spec.title,
          tableRows: combined,
        );
      } else {
        final dbRows = await DataImportService.materializeStagedPhotos(
          type: widget.preview.type,
          rows: toSave,
        );
        count = await widget.appState.commitAtomicImport(
          table: spec.dbTable,
          label: spec.title,
          rows: dbRows,
        );
      }

      if (!mounted) return;
      final photoTotal =
          toSave.fold<int>(0, (s, r) => s + r.stagedPhotos.length);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Berhasil mengimpor $count data ${spec.title}'
            '${photoTotal > 0 ? ' beserta $photoTotal foto' : ''}.',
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
            'File: ${widget.sourceFileName}'
            '${widget.preview.importedFromZip ? ' (ZIP -> ${widget.preview.innerSpreadsheetName ?? ''})' : ''}',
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
          if (widget.preview.totalMatchedPhotos > 0 ||
              widget.preview.totalMissingPhotos > 0) ...[
            const SizedBox(height: 8),
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Lampiran Foto: ${widget.preview.totalMatchedPhotos} foto ditemukan & siap disimpan'
                  '${widget.preview.totalMissingPhotos > 0 ? ' (${widget.preview.totalMissingPhotos} nama foto tidak ditemukan di ZIP/folder).' : '.'}',
                  style: const TextStyle(fontSize: 13.5),
                ),
              ),
            ),
          ],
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
                onPressed:
                    (toImportCount == 0 || _saving) ? null : _commitImport,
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
                  const DataColumn(label: Text('Foto')),
                  const DataColumn(label: Text('Ringkasan')),
                ],
                rows: widget.preview.validRows.take(80).map((r) {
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
                      DataCell(Text('${r.stagedPhotos.length}')),
                      DataCell(Text(r.summaryText)),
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

/// Layar hasil simulasi batch Kalkulator Bibit, Pupuk & HOK (Multi-Skenario dari Excel).
class _CalculatorBatchPreviewScreen extends StatelessWidget {
  final String sourceFileName;
  final List<CalculatorBatchRow> rows;
  final List<String> errors;
  final int skippedExamples;

  const _CalculatorBatchPreviewScreen({
    required this.sourceFileName,
    required this.rows,
    required this.errors,
    required this.skippedExamples,
  });

  Future<void> _exportResults(BuildContext context) async {
    final headers = [
      'Skenario',
      'Luas (ha)',
      'Jarak (cm)',
      'Stek + Sulam 10%',
      'Urea (kg)',
      'SP-36 (kg)',
      'KCl (kg)',
      'Dolomit (kg)',
      'Total HOK',
      'Estimasi Panen (ton)',
    ];
    final dataRows = rows
        .map(
          (r) => <Object>[
            r.scenarioName,
            r.areaHa,
            '${r.spacingRowCm}x${r.spacingColCm}',
            r.result.totalMaxCuttings,
            r.result.ureaKg.round(),
            r.result.sp36Kg.round(),
            r.result.kclKg.round(),
            '${r.result.dolomiteMinKg.round()}-${r.result.dolomiteMaxKg.round()}',
            r.result.laborHok.totalHok.round(),
            '${r.result.estimatedHarvestMinTon.toStringAsFixed(1)}-${r.result.estimatedHarvestMaxTon.toStringAsFixed(1)}',
          ],
        )
        .toList();
    final bytes = ExcelTemplateService.generateBatchResultXlsx(
      sheetName: 'Hasil_Kalkulator',
      headers: headers,
      dataRows: dataRows,
    );
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await BackupService.shareBinaryFile(
      filename: 'Hasil_Kalkulator_UbiTrack_$stamp.xlsx',
      bytes: bytes,
      message: 'Hasil perbandingan ${rows.length} skenario Kalkulator UbiTrack.',
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Simulasi Kalkulator (Batch)'),
        actions: [
          if (rows.isNotEmpty)
            IconButton(
              tooltip: 'Ekspor Hasil ke Excel',
              icon: const Icon(Icons.download_outlined),
              onPressed: () => _exportResults(context),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'File: $sourceFileName • ${rows.length} skenario dihitung'
            '${skippedExamples > 0 ? ' ($skippedExamples baris CONTOH dilewati)' : ''}',
            style: const TextStyle(fontSize: 14, color: Colors.black54),
          ),
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: errors
                      .map((e) => Text('- $e',
                          style: TextStyle(color: Colors.red.shade900)))
                      .toList(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (rows.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () => _exportResults(context),
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Ekspor Tabel Perbandingan ke Excel (.xlsx)'),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Skenario')),
                  DataColumn(label: Text('Luas')),
                  DataColumn(label: Text('Bibit (+10%)')),
                  DataColumn(label: Text('Urea/SP36/KCl (kg)')),
                  DataColumn(label: Text('Dolomit (kg)')),
                  DataColumn(label: Text('Total HOK')),
                  DataColumn(label: Text('Est. Panen (ton)')),
                ],
                rows: rows
                    .map(
                      (r) => DataRow(
                        cells: [
                          DataCell(Text(
                            r.scenarioName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          )),
                          DataCell(Text('${r.areaHa} ha')),
                          DataCell(Text('${r.result.totalMaxCuttings} stek')),
                          DataCell(Text(
                            '${r.result.ureaKg.round()} / ${r.result.sp36Kg.round()} / ${r.result.kclKg.round()}',
                          )),
                          DataCell(Text(
                            '${r.result.dolomiteMinKg.round()}-${r.result.dolomiteMaxKg.round()}',
                          )),
                          DataCell(Text('${r.result.laborHok.totalHok.round()} HOK')),
                          DataCell(Text(
                            '${r.result.estimatedHarvestMinTon.toStringAsFixed(1)}-${r.result.estimatedHarvestMaxTon.toStringAsFixed(1)} t',
                          )),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ] else
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Belum ada baris skenario valid. Isi mulai baris ke-4 di bawah baris CONTOH.',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Layar hasil simulasi batch Olahan Bisnis (Multi-Skenario dari Excel).
class _BusinessBatchPreviewScreen extends StatelessWidget {
  final String sourceFileName;
  final List<BusinessBatchRow> rows;
  final List<String> errors;
  final int skippedExamples;

  const _BusinessBatchPreviewScreen({
    required this.sourceFileName,
    required this.rows,
    required this.errors,
    required this.skippedExamples,
  });

  Future<void> _exportResults(BuildContext context) async {
    final headers = [
      'Skenario',
      'Panen (kg)',
      'Laba Mentah (Rp)',
      'Laba Keripik Bersih (Rp)',
      'Laba Keripik/Jam (Rp)',
      'Laba Pakan/Silase (Rp)',
      'Laba Tertinggi',
    ];
    final dataRows = rows
        .map(
          (r) => <Object>[
            r.scenarioName,
            r.freshHarvestKg,
            r.comparison.rawSale.netProfit.round(),
            r.comparison.chipsSale.netProfit.round(),
            r.comparison.chipsSale.profitPerWorkHour.round(),
            r.comparison.feedSilage.netProfit.round(),
            r.comparison.bestScenario.name,
          ],
        )
        .toList();
    final bytes = ExcelTemplateService.generateBatchResultXlsx(
      sheetName: 'Hasil_Simulasi_Olahan',
      headers: headers,
      dataRows: dataRows,
    );
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await BackupService.shareBinaryFile(
      filename: 'Hasil_Simulasi_Olahan_UbiTrack_$stamp.xlsx',
      bytes: bytes,
      message: 'Hasil perbandingan ${rows.length} skenario Simulasi Olahan UbiTrack.',
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Simulasi Olahan (Batch)'),
        actions: [
          if (rows.isNotEmpty)
            IconButton(
              tooltip: 'Ekspor Hasil ke Excel',
              icon: const Icon(Icons.download_outlined),
              onPressed: () => _exportResults(context),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'File: $sourceFileName • ${rows.length} skenario dihitung'
            '${skippedExamples > 0 ? ' ($skippedExamples baris CONTOH dilewati)' : ''}',
            style: const TextStyle(fontSize: 14, color: Colors.black54),
          ),
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: errors
                      .map((e) => Text('- $e',
                          style: TextStyle(color: Colors.red.shade900)))
                      .toList(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (rows.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () => _exportResults(context),
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Ekspor Tabel Perbandingan ke Excel (.xlsx)'),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Skenario')),
                  DataColumn(label: Text('Panen')),
                  DataColumn(label: Text('Jual Mentah')),
                  DataColumn(label: Text('Keripik (stlh tenaga)')),
                  DataColumn(label: Text('Pakan/Silase')),
                  DataColumn(label: Text('Laba Tertinggi')),
                ],
                rows: rows
                    .map(
                      (r) => DataRow(
                        cells: [
                          DataCell(Text(
                            r.scenarioName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          )),
                          DataCell(Text('${r.freshHarvestKg.toStringAsFixed(0)} kg')),
                          DataCell(Text(ReportService.formatRupiah(
                              r.comparison.rawSale.netProfit))),
                          DataCell(Text(ReportService.formatRupiah(
                              r.comparison.chipsSale.netProfit))),
                          DataCell(Text(ReportService.formatRupiah(
                              r.comparison.feedSilage.netProfit))),
                          DataCell(Text(
                            r.comparison.bestScenario.name,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade800,
                            ),
                          )),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ] else
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Belum ada baris skenario valid. Isi mulai baris ke-4 di bawah baris CONTOH.',
                ),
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
