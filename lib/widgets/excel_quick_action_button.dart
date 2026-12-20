import 'package:flutter/material.dart';
import '../screens/template_import_screen.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';

/// Tombol pintasan Excel langsung di pojok atas tiap layar utama:
/// Unduh Template (.xlsx), Impor Excel/CSV/ZIP (+ Foto), atau buka Pusat Template.
class ExcelQuickActionButton extends StatelessWidget {
  final AppState appState;
  final ImportDataType type;

  const ExcelQuickActionButton({
    super.key,
    required this.appState,
    required this.type,
  });

  void _openQuickSheet(BuildContext context) {
    final spec = ExcelTemplateService.specFor(type);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.table_chart_outlined, color: Colors.green.shade800),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Excel: ${spec.title}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              spec.supportsPhotoZip
                  ? 'Unduh template resmi (.xlsx) atau impor file .xlsx, .csv, maupun .zip berisi Excel + banyak foto.'
                  : 'Unduh template resmi (.xlsx) lalu isi di Excel/HP dan impor kembali ke UbiTrack.',
              style: const TextStyle(fontSize: 14, color: Colors.black54),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                ExcelImportFlowHelper.downloadTemplate(context, type);
              },
              icon: const Icon(Icons.download_outlined),
              label: Text('Unduh Template (${spec.fileName})'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                ExcelImportFlowHelper.pickAndImport(
                  context,
                  appState: appState,
                  type: type,
                );
              },
              icon: const Icon(Icons.upload_file_outlined),
              label: Text(
                spec.isSimulationBatch
                    ? 'Impor & Hitung Banyak Skenario (.xlsx / .csv)'
                    : (spec.supportsPhotoZip
                        ? 'Impor File Excel / CSV / ZIP (+ Foto)'
                        : 'Impor File Excel (.xlsx / .csv)'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TemplateImportScreen(appState: appState),
                  ),
                );
              },
              icon: const Icon(Icons.folder_zip_outlined, size: 18),
              label: const Text('Lihat Semua 12 Template & Unduh Paket ZIP'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: 'Template & Impor Excel',
      icon: const Icon(Icons.table_view_outlined),
      onPressed: () => _openQuickSheet(context),
    );
  }
}
