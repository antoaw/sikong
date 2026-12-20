import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';
import 'pdf_preview_screen.dart';

/// Layar "Buat Laporan" (Fase 11): pilih bagian laporan, foto, rentang tanggal,
/// ukuran kertas (A4/F4), Pratinjau PDF layar penuh + Cetak, dan Pratinjau Excel.
class ReportBuilderScreen extends StatefulWidget {
  final AppState appState;

  const ReportBuilderScreen({super.key, required this.appState});

  @override
  State<ReportBuilderScreen> createState() => _ReportBuilderScreenState();
}

class _ReportBuilderScreenState extends State<ReportBuilderScreen> {
  late ReportOptions _opts;
  bool _exportingExcel = false;
  final _dateFmt = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _opts = _loadSavedOptions();
  }

  ReportOptions _loadSavedOptions() {
    final raw = widget.appState.reportPrefsJson;
    if (raw.trim().isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        return ReportOptions.fromMap(map);
      } catch (_) {}
    }
    return const ReportOptions();
  }

  Future<void> _updateOpts(ReportOptions next) async {
    setState(() => _opts = next);
    await widget.appState.saveReportPrefs(next.toMap());
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final initialStart = _opts.startDate ?? now.subtract(const Duration(days: 30));
    final initialEnd = _opts.endDate ?? now;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: initialStart.isAfter(initialEnd) ? initialEnd : initialStart,
        end: initialEnd,
      ),
    );
    if (picked == null) return;
    await _updateOpts(
      ReportOptions(
        includeProfile: _opts.includeProfile,
        includeFinanceSummary: _opts.includeFinanceSummary,
        includePlotsCycles: _opts.includePlotsCycles,
        includeInventory: _opts.includeInventory,
        includeSeeds: _opts.includeSeeds,
        includeTransactions: _opts.includeTransactions,
        includeBeds: _opts.includeBeds,
        includeActivityLogs: _opts.includeActivityLogs,
        includePestLogs: _opts.includePestLogs,
        includePhotos: _opts.includePhotos,
        photoQuality: _opts.photoQuality,
        dateRangeMode: 'custom',
        startDate: picked.start,
        endDate: picked.end,
        paperSize: _opts.paperSize,
      ),
    );
  }

  void _openPdfPreview() {
    final farmer = widget.appState.farmer;
    if (farmer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil petani belum dimuat.')),
      );
      return;
    }

    final fileName = ExportService.buildReportFileName('pdf');
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(
          fileName: fileName,
          buildPdf: () => ExportService.generateFullReportPdfWithResult(
            farmer: farmer,
            plots: widget.appState.plots,
            cycles: widget.appState.cycles,
            transactions: widget.appState.transactions,
            inventoryItems: widget.appState.inventoryItems,
            seedStocks: widget.appState.seedStocks,
            pestLogs: widget.appState.pestLogs,
            beds: widget.appState.beds,
            activityLogs: widget.appState.activityLogs,
            tasks: widget.appState.tasks,
            options: _opts,
          ),
        ),
      ),
    );
  }

  Future<void> _showExcelPreview() async {
    final farmer = widget.appState.farmer;
    if (farmer == null) return;

    final filteredTx = widget.appState.transactions
        .where((t) => _opts.matchesDate(t.txDate))
        .toList();
    final filteredBeds = widget.appState.beds
        .where((b) => _opts.matchesDate(b.plantedDate))
        .toList();
    final filteredActs = widget.appState.activityLogs
        .where((a) => _opts.matchesDate(a.timestamp))
        .toList();
    final filteredPests = widget.appState.pestLogs
        .where((l) => _opts.matchesDate(l.observedAt))
        .toList();

    final summary = ExportService.buildExcelPreviewSummary(
      transactions: filteredTx,
      inventoryItems: widget.appState.inventoryItems,
      seedStocks: widget.appState.seedStocks,
      beds: filteredBeds,
      activityLogs: filteredActs,
      pestLogs: filteredPests,
    );

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pratinjau Laporan Excel (.xlsx)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sheet yang akan dibuat beserta jumlah baris datanya:',
                style: TextStyle(fontSize: 14.5),
              ),
              const SizedBox(height: 10),
              ...summary.map(
                (s) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sheet "${s.sheetName}"',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        s.rowCount == 0
                            ? 'Belum ada data'
                            : '${s.rowCount} baris',
                        style: TextStyle(
                          color: s.rowCount == 0
                              ? Colors.grey.shade600
                              : Colors.green.shade800,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.table_view_outlined),
            label: const Text('Ekspor Excel'),
          ),
        ],
      ),
    );

    if (proceed != true || _exportingExcel) return;
    setState(() => _exportingExcel = true);
    try {
      final bytes = ExportService.generateFullReportExcel(
        farmer: farmer,
        plots: widget.appState.plots,
        cycles: widget.appState.cycles,
        transactions: filteredTx,
        inventoryItems: widget.appState.inventoryItems,
        seedStocks: widget.appState.seedStocks,
        pestLogs: filteredPests,
        beds: filteredBeds,
        activityLogs: filteredActs,
      );
      final fileName = ExportService.buildReportFileName('xlsx');
      await BackupService.shareBinaryFile(
        filename: fileName,
        bytes: bytes,
        message: 'Laporan Excel UbiTrack ($fileName)',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor Excel: $e')),
      );
    } finally {
      if (mounted) setState(() => _exportingExcel = false);
    }
  }

  ReportOptions _copyWith({
    bool? includeProfile,
    bool? includeFinanceSummary,
    bool? includePlotsCycles,
    bool? includeInventory,
    bool? includeSeeds,
    bool? includeTransactions,
    bool? includeBeds,
    bool? includeActivityLogs,
    bool? includePestLogs,
    bool? includePhotos,
    String? photoQuality,
    String? dateRangeMode,
    String? paperSize,
  }) {
    return ReportOptions(
      includeProfile: includeProfile ?? _opts.includeProfile,
      includeFinanceSummary:
          includeFinanceSummary ?? _opts.includeFinanceSummary,
      includePlotsCycles: includePlotsCycles ?? _opts.includePlotsCycles,
      includeInventory: includeInventory ?? _opts.includeInventory,
      includeSeeds: includeSeeds ?? _opts.includeSeeds,
      includeTransactions: includeTransactions ?? _opts.includeTransactions,
      includeBeds: includeBeds ?? _opts.includeBeds,
      includeActivityLogs: includeActivityLogs ?? _opts.includeActivityLogs,
      includePestLogs: includePestLogs ?? _opts.includePestLogs,
      includePhotos: includePhotos ?? _opts.includePhotos,
      photoQuality: photoQuality ?? _opts.photoQuality,
      dateRangeMode: dateRangeMode ?? _opts.dateRangeMode,
      startDate: _opts.startDate,
      endDate: _opts.endDate,
      paperSize: paperSize ?? _opts.paperSize,
    );
  }

  @override
  Widget build(BuildContext context) {
    final customLabel = (_opts.startDate != null && _opts.endDate != null)
        ? '${_dateFmt.format(_opts.startDate!)} - ${_dateFmt.format(_opts.endDate!)}'
        : 'Pilih rentang tanggal';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat Laporan & Cetak'),
        actions: const [
          HelpActionButton(screenKey: 'laporan'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const CollapsibleGuideBanner(
            title: 'Cara Buat, Pratinjau & Cetak Laporan',
            steps: [
              'Centang bagian laporan yang ingin dicetak, pilih ukuran kertas (A4/F4) dan opsi foto.',
              'Tekan "Pratinjau & Cetak PDF" untuk melihat tampilan halaman sebelum dicetak atau dibagikan ke WhatsApp.',
              'Atau tekan "Pratinjau & Ekspor Excel" untuk membuat buku kerja Excel 7 sheet.',
            ],
            tip:
                'Laporan sekarang ikut menampilkan Diagram Donut dan Alur Progres Utuh 7 Tahap!',
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: const GlossaryText(
              'Pilih bagian laporan yang ingin dicetak atau dibagikan. Laporan memuat ringkasan omzet, laba bersih, bedengan, dan diagram progres yang terbaca meski dicetak hitam-putih.',
              style: TextStyle(fontSize: 14.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),

          // 1. Pilihan Bagian Laporan (dapat dilipat agar ringkas)
          Card(
            child: ExpansionTile(
              initiallyExpanded: true,
              title: const Text(
                'Bagian Laporan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Centang bagian yang ingin disertakan'),
              children: [
                CheckboxListTile(
                  title: const Text('Profil dan Lahan'),
                  value: _opts.includeProfile,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeProfile: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Ringkasan Keuangan & Diagram'),
                  value: _opts.includeFinanceSummary,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeFinanceSummary: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Petak dan Siklus'),
                  value: _opts.includePlotsCycles,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includePlotsCycles: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Inventaris'),
                  value: _opts.includeInventory,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeInventory: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Bibit'),
                  value: _opts.includeSeeds,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeSeeds: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Transaksi'),
                  value: _opts.includeTransactions,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeTransactions: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Bedengan'),
                  value: _opts.includeBeds,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeBeds: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Riwayat Aktivitas'),
                  value: _opts.includeActivityLogs,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includeActivityLogs: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Hama dan Penyakit'),
                  value: _opts.includePestLogs,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includePestLogs: v ?? true)),
                ),
                CheckboxListTile(
                  title: const Text('Foto Dokumentasi'),
                  value: _opts.includePhotos,
                  onChanged: (v) =>
                      _updateOpts(_copyWith(includePhotos: v ?? true)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 2. Pengaturan Foto, Rentang Tanggal & Ukuran Kertas
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pengaturan Cetak & Rentang Data',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Sertakan Foto Dokumentasi'),
                    subtitle: const Text(
                      'Matikan agar ukuran file lebih kecil & lebih cepat dibuat',
                    ),
                    value: _opts.includePhotos,
                    onChanged: (v) =>
                        _updateOpts(_copyWith(includePhotos: v)),
                  ),
                  if (_opts.includePhotos) ...[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: ValueKey('qual_${_opts.photoQuality}'),
                      initialValue: _opts.photoQuality,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kualitas Foto',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'hemat',
                          child: Text('Hemat (Cepat & Ringan untuk WhatsApp)'),
                        ),
                        DropdownMenuItem(
                          value: 'standar',
                          child: Text('Standar (Lebih Tajam untuk Cetak)'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          _updateOpts(_copyWith(photoQuality: v));
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('range_${_opts.dateRangeMode}'),
                    initialValue: _opts.dateRangeMode,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Rentang Tanggal',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text('Semua Data'),
                      ),
                      DropdownMenuItem(
                        value: 'this_month',
                        child: Text('Bulan Ini Saja'),
                      ),
                      DropdownMenuItem(
                        value: 'custom',
                        child: Text('Pilih Tanggal Sendiri'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      if (v == 'custom') {
                        _pickDateRange();
                      } else {
                        _updateOpts(_copyWith(dateRangeMode: v));
                      }
                    },
                  ),
                  if (_opts.dateRangeMode == 'custom') ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _pickDateRange,
                        icon: const Icon(Icons.date_range),
                        label: Text(customLabel),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('paper_${_opts.paperSize}'),
                    initialValue: _opts.paperSize,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ukuran Kertas Cetak',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'A4',
                        child: Text('A4 (210 x 297 mm - Bawaan)'),
                      ),
                      DropdownMenuItem(
                        value: 'F4',
                        child: Text('F4 / Folio (215 x 330 mm)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) _updateOpts(_copyWith(paperSize: v));
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: _openPdfPreview,
              icon: const Icon(Icons.preview_outlined),
              label: const Text(
                'Pratinjau & Cetak PDF',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _exportingExcel ? null : _showExcelPreview,
              icon: _exportingExcel
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.table_chart_outlined),
              label: const Text(
                'Pratinjau & Ekspor Excel (.xlsx)',
                style: TextStyle(fontSize: 15.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
