import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../data/pest_rules_data.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/pest_detector_service.dart';
import '../services/photo_quality_service.dart';
import '../state/app_state.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';
import 'pest_screen.dart';

/// Layar Kamera SCAN Tahap A (tanpa deteksi AI), terasa seperti kamera scan dompet digital.
/// Menggunakan resolusi menengah dan melepas CameraController saat keluar atau aplikasi di latar belakang.
class ScanCameraScreen extends StatefulWidget {
  final AppState appState;

  const ScanCameraScreen({super.key, required this.appState});

  @override
  State<ScanCameraScreen> createState() => _ScanCameraScreenState();
}

class _ScanCameraScreenState extends State<ScanCameraScreen>
    with WidgetsBindingObserver {
  static const List<String> _plantParts = [
    'Daun',
    'Batang',
    'Akar/Umbi',
    'Kebun',
  ];

  CameraController? _controller;
  bool _initializing = false;
  bool _capturing = false;
  bool _torchOn = false;
  bool _needsPrePermissionIntro = true;
  bool _permissionDenied = false;
  String? _cameraError;
  String _selectedPart = 'Daun';

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_isDesktop) {
      _needsPrePermissionIntro = false;
      _cameraError =
          'Mode Laptop/Komputer: pilih foto daun, batang, atau umbi dari folder komputer Anda untuk cek kualitas, beri Label Manual, dan catat gejala.';
      return;
    }
    // Jika pengguna sudah pernah membuka kamera/menutup panduan sebelumnya, langsung inisialisasi;
    // sebaliknya tampilkan penjelasan singkat izin kamera yang ramah terlebih dahulu.
    if (widget.appState.hidePhotoGuide) {
      _needsPrePermissionIntro = false;
      _initCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _controller;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed &&
        ctrl == null &&
        !_needsPrePermissionIntro &&
        !_permissionDenied) {
      _initCamera();
    }
  }

  Future<void> _releaseCamera() async {
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      try {
        if (ctrl.value.isInitialized) {
          await ctrl.setFlashMode(FlashMode.off);
        }
      } catch (_) {}
      try {
        await ctrl.dispose();
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _torchOn = false);
    }
  }

  Future<void> _initCamera() async {
    if (_initializing) return;
    if (kIsWeb || _isDesktop) {
      setState(() {
        _cameraError =
            'Mode Laptop/Komputer: gunakan tombol Galeri untuk memilih foto tanaman dari komputer Anda.';
      });
      return;
    }

    setState(() {
      _initializing = true;
      _permissionDenied = false;
      _cameraError = null;
      _needsPrePermissionIntro = false;
    });

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError = 'Kamera tidak ditemukan pada perangkat ini.';
          _initializing = false;
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final ctrl = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _initializing = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('access') ||
          e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _permissionDenied = denied;
        _cameraError = denied
            ? 'Izin kamera belum diberikan. Anda tetap bisa memilih foto dari Galeri atau mengaktifkan izin kamera di Pengaturan HP.'
            : 'Kamera belum siap (${e.description ?? e.code}). Gunakan tombol Galeri sebagai alternatif.';
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraError = 'Kamera tidak dapat dibuka: $e';
        _initializing = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releaseCamera();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      final next = !_torchOn;
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _torchOn = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Senter (flash) tidak tersedia di perangkat ini.')),
      );
    }
  }

  Future<void> _capturePhoto() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    try {
      final shot = await ctrl.takePicture();
      final bytes = await shot.readAsBytes();
      if (!mounted) return;
      await _evaluateAndProceed(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      await _evaluateAndProceed(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto dari galeri: $e')),
      );
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _evaluateAndProceed(Uint8List rawBytes) async {
    final quality = PhotoQualityService.analyzeImageBytes(rawBytes);
    if (!quality.isOk) {
      final keepAnyway = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 8),
              Expanded(child: Text('Kualitas Foto Perlu Dicek')),
            ],
          ),
          content: Text(
            quality.message,
            style: const TextStyle(fontSize: 15.5, height: 1.4),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ulangi', style: TextStyle(fontSize: 15)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tetap pakai', style: TextStyle(fontSize: 15)),
            ),
          ],
        ),
      );
      if (keepAnyway != true || !mounted) return;
    }

    // Lepas kamera sebelum masuk layar hasil agar ringan di HP spesifikasi rendah
    await _releaseCamera();
    if (!mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ScanResultScreen(
          appState: widget.appState,
          rawPhotoBytes: rawBytes,
          initialPlantPart: _selectedPart,
        ),
      ),
    );

    if (mounted && !_needsPrePermissionIntro && !_permissionDenied) {
      await _initCamera();
    }
  }

  void _showPhotoGuideDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Panduan Foto yang Baik'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Jarak kamera sekitar 30 cm dari daun atau batang.'),
            SizedBox(height: 6),
            Text('2. Cahaya cukup terang dan tidak tertutup bayangan tubuh.'),
            SizedBox(height: 6),
            Text('3. Fokus tepat pada gejala (bercak, kutu, jaring halus).'),
            SizedBox(height: 6),
            Text('4. Pastikan tangan tidak menutupi objek foto.'),
            SizedBox(height: 6),
            Text('5. Gunakan latar sederhana agar mudah diamati PPL.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _openPestScreen({int initialTab = 0}) {
    _releaseCamera();
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PestScreen(
          appState: widget.appState,
          initialTabIndex: initialTab,
        ),
      ),
    ).then((_) {
      if (mounted && !_needsPrePermissionIntro && !_permissionDenied) {
        _initCamera();
      }
    });
  }

  void _showSettingsHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cara Mengaktifkan Izin Kamera'),
        content: const Text(
          '1. Buka Pengaturan HP Android Anda.\n'
          '2. Pilih Aplikasi > UbiTrack > Izin (Permissions).\n'
          '3. Aktifkan izin Kamera.\n'
          '4. Kembali ke UbiTrack lalu tekan "Coba Buka Kamera Lagi".',
          style: TextStyle(fontSize: 15, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _initCamera();
            },
            child: const Text('Coba Buka Kamera Lagi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_needsPrePermissionIntro) {
      return Scaffold(
        backgroundColor: const Color(0xFF102014),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('Kamera SCAN Tanaman'),
          actions: const [
            HelpActionButton(screenKey: 'scan'),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.green.shade800,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.document_scanner_outlined,
                  size: 50,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'UbiTrack Memerlukan Izin Kamera',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Kamera dipakai hanya untuk memotret daun, batang, atau umbi singkong secara offline agar mudah didiagnosa dan dikumpulkan ke dataset kebun Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 15.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _initCamera,
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text(
                    'Izinkan & Buka Kamera',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: _pickFromGallery,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text(
                    'Pilih Foto dari Galeri Saja',
                    style: TextStyle(fontSize: 15.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.greenAccent,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _openPestScreen(initialTab: 0),
                      icon: const Icon(Icons.medical_services_outlined),
                      label: const Text('Diagnosa Gejala'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.greenAccent,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _openPestScreen(initialTab: 1),
                      icon: const Icon(Icons.collections_outlined),
                      label: const Text('Dataset Foto'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final ctrl = _controller;
    final cameraReady = ctrl != null && ctrl.value.isInitialized;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Pratinjau Kamera atau Fallback ramah bila izin ditolak/tidak tersedia
            if (cameraReady)
              Center(child: CameraPreview(ctrl))
            else if (_initializing)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.greenAccent),
                    SizedBox(height: 12),
                    Text(
                      'Menyiapkan kamera...',
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ],
                ),
              )
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.no_photography_outlined,
                        color: Colors.orangeAccent,
                        size: 56,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _cameraError ?? 'Kamera belum tersedia.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (_permissionDenied)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 48),
                          ),
                          onPressed: _showSettingsHelpDialog,
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Buka Panduan Pengaturan'),
                        ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white60),
                          minimumSize: const Size(220, 48),
                        ),
                        onPressed: _pickFromGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Pilih Foto dari Galeri'),
                      ),
                    ],
                  ),
                ),
              ),

            // 2. Bingkai Panduan Sudut (Corner Brackets) ala kamera scan dompet digital
            if (cameraReady)
              IgnorePointer(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 250,
                        height: 250,
                        child: CustomPaint(
                          painter: _CornerBracketPainter(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Arahkan ke bagian tanaman yang sakit',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // 3. Bilah Atas: Tutup, Panduan Foto, & Pemilih Cepat Bagian Tanaman
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.5),
                          foregroundColor: Colors.white,
                        ),
                        tooltip: 'Tutup kamera',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 44),
                        ),
                        onPressed: _showPhotoGuideDialog,
                        icon: const Icon(Icons.tips_and_updates_outlined, size: 18),
                        label: const Text('Panduan Foto'),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const IconTheme(
                          data: IconThemeData(color: Colors.white),
                          child: HelpActionButton(screenKey: 'scan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _plantParts.map((part) {
                        final selected = part == _selectedPart;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(
                              part,
                              style: TextStyle(
                                color: selected ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            selected: selected,
                            selectedColor: Colors.green.shade700,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.88),
                            onSelected: (_) =>
                                setState(() => _selectedPart = part),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // 4. Bilah Bawah: Pintasan Diagnosa & Dataset + Senter, Tombol Foto Besar, Galeri
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.85),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () => _openPestScreen(initialTab: 0),
                          icon: const Icon(Icons.medical_services_outlined, size: 18),
                          label: const Text('Diagnosa Gejala'),
                        ),
                        const SizedBox(width: 12),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () => _openPestScreen(initialTab: 1),
                          icon: const Icon(Icons.collections_bookmark_outlined, size: 18),
                          label: const Text('Dataset Foto'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _BottomCamButton(
                          icon: _torchOn ? Icons.flash_on : Icons.flash_off,
                          label: _torchOn ? 'Senter Nyala' : 'Senter',
                          onTap: cameraReady ? _toggleTorch : null,
                        ),
                        GestureDetector(
                          onTap: (cameraReady && !_capturing)
                              ? _capturePhoto
                              : null,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 4),
                              color: _capturing
                                  ? Colors.grey
                                  : Colors.green.shade600,
                            ),
                            child: _capturing
                                ? const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 3,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 34,
                                  ),
                          ),
                        ),
                        _BottomCamButton(
                          icon: Icons.photo_library_outlined,
                          label: 'Galeri',
                          onTap: _capturing ? null : _pickFromGallery,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomCamButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _BottomCamButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 68, minHeight: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: onTap == null ? Colors.white38 : Colors.white,
              size: 26,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: onTap == null ? Colors.white38 : Colors.white,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 4.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 34.0;
    final w = size.width;
    final h = size.height;

    // Kiri atas
    canvas.drawLine(const Offset(0, len), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(len, 0), paint);
    // Kanan atas
    canvas.drawLine(Offset(w - len, 0), Offset(w, 0), paint);
    canvas.drawLine(Offset(w, 0), Offset(w, len), paint);
    // Kiri bawah
    canvas.drawLine(Offset(0, h - len), Offset(0, h), paint);
    canvas.drawLine(Offset(0, h), Offset(len, h), paint);
    // Kanan bawah
    canvas.drawLine(Offset(w - len, h), Offset(w, h), paint);
    canvas.drawLine(Offset(w, h), Offset(w, h - len), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Layar Hasil setelah foto diambil: pratinjau, Label Manual (TANPA label/persentase AI),
/// daftar centang gejala singkat, dugaan awal, Hubungi PPL, dan simpan ke dataset.
class ScanResultScreen extends StatefulWidget {
  final AppState appState;
  final Uint8List rawPhotoBytes;
  final String initialPlantPart;

  const ScanResultScreen({
    super.key,
    required this.appState,
    required this.rawPhotoBytes,
    required this.initialPlantPart,
  });

  @override
  State<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends State<ScanResultScreen> {
  static const List<String> _plantParts = [
    'Daun',
    'Batang',
    'Akar/Umbi',
    'Kebun',
  ];

  static const List<({String key, String label})> _manualLabelOptions = [
    (key: 'tungau_merah', label: 'Tungau Merah'),
    (key: 'kutu_putih', label: 'Kutu Putih'),
    (key: 'hawar_bakteri', label: 'Hawar Bakteri'),
    (key: 'busuk_akar', label: 'Busuk Akar / Umbi'),
    (key: 'virus_mosaik', label: 'Virus Mosaik'),
    (key: 'babi_tikus', label: 'Babi Hutan / Tikus'),
    (key: 'sehat', label: 'Tanaman Sehat'),
    (key: '', label: 'Belum Pasti'),
  ];

  late String _plantPart;
  String _manualLabel = '';
  final Set<String> _selectedSymptoms = {};
  final _noteCtrl = TextEditingController();
  final _actionCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _plantPart = widget.initialPlantPart;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _actionCtrl.dispose();
    super.dispose();
  }

  Future<void> _contactPpl(String suspectedName) async {
    final phone = widget.appState.pplPhone.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nomor PPL belum diisi. Simpan nomor PPL di menu Lainnya > Pengaturan.',
          ),
        ),
      );
      return;
    }
    final hst = widget.appState.activeCycle?.ageInDays ?? 0;
    final msg =
        'Halo Pak/Bu PPL ${widget.appState.pplName}, saya petani ${widget.appState.farmer?.name ?? ''}. '
        'Saya mendapati gejala pada $_plantPart (umur $hst HST) dengan dugaan awal: $suspectedName. '
        'Mohon saran penanganannya.';
    await BackupService.openWhatsAppChat(phone: phone, message: msg);
  }

  Future<void> _saveScan() async {
    if (_saving) return;
    final cycle = widget.appState.activeCycle;
    if (cycle == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada siklus tanam aktif. Buat petak & siklus dulu di menu Kebun.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final detector = PestDetectorRegistry.activeDetector;
      final results = detector.detect(symptoms: _selectedSymptoms);
      final top = results.isNotEmpty ? results.first : null;

      final manualDisplay = _manualLabelOptions
          .firstWhere(
            (o) => o.key == _manualLabel,
            orElse: () => (key: '', label: 'Belum Pasti'),
          )
          .label;

      final suspectedName = top?.rule.name ??
          (_manualLabel.isNotEmpty
              ? manualDisplay
              : 'Pengamatan Kamera (Belum Pasti)');

      final savedPath = await PhotoQualityService.saveCompressedScanPhoto(
        rawBytes: widget.rawPhotoBytes,
        manualLabel: _manualLabel,
      );

      final now = DateTime.now();
      final hst = cycle.ageInDays > 0 ? cycle.ageInDays : 0;

      await widget.appState.addPestLog(
        cycleId: cycle.id,
        symptomIds: _selectedSymptoms.toList(),
        suspectedPest: suspectedName,
        matchScore: 0,
        photoPath: savedPath,
        photos: [
          PhotoAttachment(
            path: savedPath,
            caption: '$_plantPart | $hst HST | $manualDisplay',
            takenAt: now,
          ),
        ],
        manualLabel: _manualLabel,
        plantPart: _plantPart,
        plantAgeDays: hst,
        weather: '',
        symptomAgeDays: 0,
        actionTaken: _actionCtrl.text,
        note: _noteCtrl.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Foto & catatan berhasil disimpan ke Dataset dan Riwayat Hama.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detector = PestDetectorRegistry.activeDetector;
    final results = detector.detect(symptoms: _selectedSymptoms);
    final hst = widget.appState.activeCycle?.ageInDays ?? 0;
    final todayStr = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
    final partSymptoms = kSymptomOptions
        .where((s) => s.part == _plantPart || _selectedSymptoms.contains(s.id))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Foto & Catat Gejala'),
        actions: const [
          HelpActionButton(screenKey: 'scan'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Pratinjau Foto (bisa diketuk penuh)
          GestureDetector(
            onTap: () async {
              final tempPath = await PhotoQualityService.saveCompressedScanPhoto(
                rawBytes: widget.rawPhotoBytes,
                manualLabel: 'preview',
              );
              if (!context.mounted) return;
              await Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PhotoViewerScreen(
                    photos: [
                      PhotoAttachment(
                        path: tempPath,
                        caption: '$_plantPart | $hst HST',
                        takenAt: DateTime.now(),
                      ),
                    ],
                    initialIndex: 0,
                    title: 'Pratinjau Foto SCAN',
                  ),
                ),
              );
              try {
                await File(tempPath).delete();
              } catch (_) {}
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Image.memory(
                    widget.rawPhotoBytes,
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                  Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$todayStr | Umur $hst HST',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Pilihan Bagian Tanaman & Label Manual
          DropdownButtonFormField<String>(
            key: ValueKey('scan_part_$_plantPart'),
            initialValue: _plantPart,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Bagian Tanaman',
              border: OutlineInputBorder(),
            ),
            items: _plantParts
                .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _plantPart = v);
            },
          ),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            key: ValueKey('scan_label_$_manualLabel'),
            initialValue: _manualLabel,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Label Manual (Kategori Dataset)',
              helperText: 'Diisi manual oleh petani untuk catatan & dataset kebun.',
              helperMaxLines: 2,
              border: OutlineInputBorder(),
            ),
            items: _manualLabelOptions
                .map(
                  (o) => DropdownMenuItem(
                    value: o.key,
                    child: Text(o.label),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _manualLabel = v);
            },
          ),
          const SizedBox(height: 16),

          // Daftar centang gejala singkat
          const Text(
            'Centang Gejala yang Terlihat (Opsional):',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          ...partSymptoms.map(
            (s) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: GlossaryText(
                s.label,
                style: const TextStyle(fontSize: 14.5),
              ),
              value: _selectedSymptoms.contains(s.id),
              onChanged: (checked) {
                setState(() {
                  if (checked == true) {
                    _selectedSymptoms.add(s.id);
                  } else {
                    _selectedSymptoms.remove(s.id);
                  }
                });
              },
            ),
          ),

          // Dugaan awal (TANPA persentase keyakinan AI)
          if (results.isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.orange.shade900),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Dugaan Awal: ${results.first.rule.name}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const GlossaryText(
                      'Ini hanya dugaan awal. Konfirmasi ke PPL sebelum memakai pestisida kimia.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Saran Penanganan:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    ...results.first.rule.actions.map(
                      (a) => Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('- $a', style: const TextStyle(fontSize: 14)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () => _contactPpl(results.first.rule.name),
                        icon: const Icon(Icons.support_agent),
                        label: const Text('Hubungi PPL via WhatsApp'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),
          TextField(
            controller: _actionCtrl,
            style: const TextStyle(fontSize: 15.5),
            decoration: const InputDecoration(
              labelText: 'Tindakan yang Sudah Dilakukan (Opsional)',
              hintText: 'Contoh: Pangkas daun sakit, semprot air sabun',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 3,
            style: const TextStyle(fontSize: 15.5),
            decoration: const InputDecoration(
              labelText: 'Catatan Lapangan (Opsional)',
              hintText: 'Lokasi bedengan atau jumlah rumpun terdampak',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: _saving ? null : _saveScan,
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text(
                'Simpan ke Dataset & Riwayat',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
