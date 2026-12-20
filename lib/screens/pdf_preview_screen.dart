import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';

/// Layar Pratinjau PDF layar penuh: bisa digeser per halaman, di-zoom, menampilkan
/// nomor halaman, indikator proses + batal, serta tombol Cetak, Bagikan, Simpan, dan Ubah Pengaturan.
class PdfPreviewScreen extends StatefulWidget {
  final Future<PdfReportBuildResult> Function() buildPdf;
  final String fileName;
  final String title;

  const PdfPreviewScreen({
    super.key,
    required this.buildPdf,
    required this.fileName,
    this.title = 'Pratinjau Laporan PDF',
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  final PageController _pageCtrl = PageController();
  bool _loading = true;
  bool _cancelled = false;
  bool _busyAction = false;
  String? _error;
  Uint8List? _pdfBytes;
  bool _downgradedQuality = false;
  final List<Uint8List> _pageImages = [];
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _generateAndRasterize();
  }

  @override
  void dispose() {
    _cancelled = true;
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateAndRasterize() async {
    try {
      final result = await widget.buildPdf();
      if (_cancelled || !mounted) return;

      _pdfBytes = result.bytes;
      _downgradedQuality = result.downgradedPhotoQuality;

      // Render halaman PDF menjadi gambar pratinjau agar bisa digeser & di-zoom mulus
      await for (final page in Printing.raster(result.bytes, dpi: 110)) {
        if (_cancelled || !mounted) return;
        final png = await page.toPng();
        if (_cancelled || !mounted) return;
        setState(() {
          _pageImages.add(png);
        });
      }

      if (!mounted || _cancelled) return;
      setState(() => _loading = false);

      if (_downgradedQuality && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text(
              'Foto sangat banyak: kualitas foto diturunkan otomatis ke "Hemat" agar tidak kehabisan memori HP.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _error = 'Gagal membuat pratinjau PDF: $e';
        _loading = false;
      });
    }
  }

  Future<void> _printPdf() async {
    final bytes = _pdfBytes;
    if (bytes == null || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      await Printing.layoutPdf(
        name: widget.fileName,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dialog cetak gagal dibuka: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _sharePdf() async {
    final bytes = _pdfBytes;
    if (bytes == null || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      await BackupService.shareBinaryFile(
        filename: widget.fileName,
        bytes: bytes,
        message: 'Laporan UbiTrack (${widget.fileName})',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membagikan PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _savePdfToDevice() async {
    final bytes = _pdfBytes;
    if (bytes == null || _busyAction) return;
    setState(() => _busyAction = true);
    try {
      if (kIsWeb) {
        await _sharePdf();
        return;
      }

      String? savedPath;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        try {
          final dl = await getDownloadsDirectory();
          if (dl != null && await dl.exists()) {
            final dest = p.join(dl.path, widget.fileName);
            await File(dest).writeAsBytes(bytes, flush: true);
            savedPath = dest;
          }
        } catch (_) {
          savedPath = null;
        }
      } else {
        // Coba simpan ke folder Download Android lebih dulu; bila izin penyimpanan ditolak,
        // otomatis fallback ke folder dokumen aplikasi tanpa crash.
        final downloadDir = Directory('/storage/emulated/0/Download');
        try {
          if (await downloadDir.exists()) {
            final dest = p.join(downloadDir.path, widget.fileName);
            await File(dest).writeAsBytes(bytes, flush: true);
            savedPath = dest;
          }
        } catch (_) {
          savedPath = null;
        }
      }

      if (savedPath == null) {
        final appDir = await getApplicationDocumentsDirectory();
        final reportDir = Directory(p.join(appDir.path, 'ubitrack_reports'));
        if (!await reportDir.exists()) {
          await reportDir.create(recursive: true);
        }
        final dest = p.join(reportDir.path, widget.fileName);
        await File(dest).writeAsBytes(bytes, flush: true);
        savedPath = dest;
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Laporan Berhasil Disimpan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nama file: ${widget.fileName}'),
              const SizedBox(height: 8),
              const Text(
                'Lokasi penyimpanan:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              SelectableText(
                savedPath!,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _sharePdf();
              },
              child: const Text('Bagikan Juga'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Izin penyimpanan HP tidak tersedia. Gunakan tombol "Bagikan" atau "Cetak > Simpan sebagai PDF". ($e)',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalPages = _pageImages.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (totalPages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Chip(
                  label: Text(
                    'Hal ${_currentPage + 1} / $totalPages',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline,
                        color: Colors.red.shade700, size: 52),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15.5),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Ubah Pengaturan'),
                    ),
                  ],
                ),
              ),
            )
          : (_loading && _pageImages.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        const Text(
                          'Menyusun pratinjau PDF...\nLaporan dengan banyak foto membutuhkan beberapa detik.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15.5),
                        ),
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(140, 48),
                          ),
                          onPressed: () {
                            _cancelled = true;
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.close),
                          label: const Text('Batal'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (_loading)
                      const LinearProgressIndicator(minHeight: 3),
                    Expanded(
                      child: Container(
                        color: Colors.grey.shade200,
                        child: PageView.builder(
                          controller: _pageCtrl,
                          itemCount: _pageImages.length,
                          onPageChanged: (i) =>
                              setState(() => _currentPage = i),
                          itemBuilder: (_, i) => InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4.0,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Card(
                                  elevation: 4,
                                  child: Image.memory(
                                    _pageImages[i],
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, -2),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: (_pdfBytes == null || _busyAction)
                                        ? null
                                        : _printPdf,
                                    icon: const Icon(Icons.print_outlined, size: 18),
                                    label: const Text('Cetak'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: (_pdfBytes == null || _busyAction)
                                        ? null
                                        : _sharePdf,
                                    icon: const Icon(Icons.share_outlined, size: 18),
                                    label: const Text('Bagikan'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: (_pdfBytes == null || _busyAction)
                                        ? null
                                        : _savePdfToDevice,
                                    icon: const Icon(Icons.save_alt, size: 18),
                                    label: const Text('Simpan'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: TextButton.icon(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.tune, size: 18),
                                label: const Text('Ubah Pengaturan Laporan'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
