import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../config/app_config.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../services/report_service.dart';
import '../services/zip_backup_service.dart';
import '../state/app_state.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';
import 'report_builder_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AppState appState;
  final String? initialFocusSection;

  const ProfileScreen({
    super.key,
    required this.appState,
    this.initialFocusSection,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _groupCtrl = TextEditingController();
  final _villageCtrl = TextEditingController();
  final _landCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _pplNameCtrl = TextEditingController();
  final _pplPhoneCtrl = TextEditingController();
  final _supabaseUrlCtrl = TextEditingController();
  final _supabaseKeyCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _timezone = 'Asia/Makassar';
  bool _requireLogin = false;
  bool _allowCellularPhotos = false;
  bool _obscurePass = true;
  bool _obscureKey = true;
  String? _photoPath;
  String? _landErr;
  bool _loaded = false;
  bool _exporting = false;
  bool _syncing = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _groupCtrl.dispose();
    _villageCtrl.dispose();
    _landCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _pplNameCtrl.dispose();
    _pplPhoneCtrl.dispose();
    _supabaseUrlCtrl.dispose();
    _supabaseKeyCtrl.dispose();
    super.dispose();
  }

  void _syncFromState() {
    final f = widget.appState.farmer;
    if (f == null || _loaded) return;
    _loaded = true;
    _nameCtrl.text = f.name;
    _groupCtrl.text = f.farmerGroup;
    _villageCtrl.text = f.village;
    _landCtrl.text = f.totalLandHa.toString();
    _usernameCtrl.text = f.username;
    _timezone = f.timezone;
    _requireLogin = f.requireLogin;
    _photoPath = f.photoPath;
    _pplNameCtrl.text = widget.appState.pplName;
    _pplPhoneCtrl.text = widget.appState.pplPhone;
    _supabaseUrlCtrl.text = widget.appState.supabaseUrl;
    _supabaseKeyCtrl.text = widget.appState.supabaseAnonKey;
    _allowCellularPhotos = widget.appState.syncAllowCellularPhotos;
  }

  Future<void> _pickProfilePhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (picked == null) return;
      final saved = await BackupService.savePhotoPermanently(
        sourcePath: picked.path,
        subfolder: 'sikong_profile_photos',
        prefix: 'profil',
      );
      if (!mounted) return;
      setState(() => _photoPath = saved);
      await _saveProfile(silent: false);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Tidak dapat mengakses kamera/galeri pada perangkat ini.'),
        ),
      );
    }
  }

  Future<void> _saveProfile({bool silent = false}) async {
    final land = double.tryParse(_landCtrl.text.trim().replaceAll(',', '.'));
    if (land == null || land <= 0) {
      setState(() => _landErr = 'Luas tanah wajib diisi dan lebih dari 0 ha.');
      return;
    }
    setState(() => _landErr = null);

    final currentHasPass =
        (widget.appState.farmer?.passwordHash.isNotEmpty ?? false);
    final newPass = _passwordCtrl.text.trim();

    if (_requireLogin && !currentHasPass && newPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Isi password terlebih dahulu untuk mengaktifkan kunci login.',
          ),
        ),
      );
      return;
    }

    await widget.appState.updateFarmerProfile(
      name: _nameCtrl.text.isEmpty ? 'Petani UbiTrack' : _nameCtrl.text,
      farmerGroup: _groupCtrl.text,
      village: _villageCtrl.text,
      timezone: _timezone,
      totalLandHa: land,
      photoPath: _photoPath,
      username: _usernameCtrl.text,
      newPassword: newPass.isEmpty ? null : newPass,
      requireLogin: _requireLogin,
    );

    await widget.appState.savePplContact(
      name: _pplNameCtrl.text,
      phone: _pplPhoneCtrl.text,
    );

    if (!mounted) return;
    _passwordCtrl.clear();
    if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil, kontak PPL & akun tersimpan!')),
      );
    }
  }

  Future<({bool includePhotos, String quality})?> _askPdfOptions() async {
    bool includePhotos = true;
    String quality = 'hemat';
    return showDialog<({bool includePhotos, String quality})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Opsi Ekspor Laporan PDF'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sertakan foto dokumentasi'),
                subtitle: const Text(
                  'Maksimal 6 foto per halaman dengan keterangan jelas',
                  style: TextStyle(fontSize: 12),
                ),
                value: includePhotos,
                onChanged: (v) => setDialogState(() => includePhotos = v),
              ),
              if (includePhotos) ...[
                const SizedBox(height: 8),
                const Text(
                  'Kualitas Foto:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Hemat (Ringan WA)'),
                      selected: quality == 'hemat',
                      onSelected: (_) => setDialogState(() => quality = 'hemat'),
                    ),
                    ChoiceChip(
                      label: const Text('Standar (Lebih Tajam)'),
                      selected: quality == 'standar',
                      onSelected: (_) =>
                          setDialogState(() => quality = 'standar'),
                    ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                (includePhotos: includePhotos, quality: quality),
              ),
              child: const Text('Buat PDF'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportFullPdf() async {
    final farmer = widget.appState.farmer;
    if (farmer == null) return;
    final opts = await _askPdfOptions();
    if (opts == null) return;

    setState(() => _exporting = true);
    try {
      final bytes = await ExportService.generateFullReportPdf(
        farmer: farmer,
        plots: widget.appState.plots,
        cycles: widget.appState.cycles,
        transactions: widget.appState.transactions,
        inventoryItems: widget.appState.inventoryItems,
        seedStocks: widget.appState.seedStocks,
        pestLogs: widget.appState.pestLogs,
        beds: widget.appState.beds,
        activityLogs: widget.appState.activityLogs,
        includePhotos: opts.includePhotos,
        photoQuality: opts.quality,
      );
      await widget.appState.logActivity(
        category: 'sistem',
        action: 'ekspor',
        title: 'Ekspor Laporan Lengkap PDF',
      );
      final filename = ExportService.buildReportFileName('pdf');
      await BackupService.shareBinaryFile(
        filename: filename,
        bytes: bytes,
        mimeType: 'application/pdf',
        message: 'Laporan Akhir Menyeluruh UbiTrack — ${farmer.name}',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFullExcel() async {
    final farmer = widget.appState.farmer;
    if (farmer == null) return;
    setState(() => _exporting = true);
    try {
      final bytes = ExportService.generateFullReportExcel(
        farmer: farmer,
        plots: widget.appState.plots,
        cycles: widget.appState.cycles,
        transactions: widget.appState.transactions,
        inventoryItems: widget.appState.inventoryItems,
        seedStocks: widget.appState.seedStocks,
        pestLogs: widget.appState.pestLogs,
        beds: widget.appState.beds,
        activityLogs: widget.appState.activityLogs,
      );
      await widget.appState.logActivity(
        category: 'sistem',
        action: 'ekspor',
        title: 'Ekspor Laporan Lengkap Excel (.xlsx)',
      );
      final filename = ExportService.buildReportFileName('xlsx');
      await BackupService.shareBinaryFile(
        filename: filename,
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        message: 'Laporan Akhir Menyeluruh Excel (.xlsx) UbiTrack — ${farmer.name}',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _backupZipNow() async {
    setState(() => _exporting = true);
    try {
      final res = await widget.appState.createFullZipBackup();
      await BackupService.shareBinaryFile(
        filename: res.filename,
        bytes: res.bytes,
        mimeType: 'application/zip',
        message:
            'Cadangan Data & Foto UbiTrack (${res.filename}). Simpan ke WhatsApp, Google Drive, atau penyimpanan HP.',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _confirmAndRestoreZipFile(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final summary = ZipBackupService.inspectZipBackupBytes(bytes);
      if (!mounted) return;

      bool overwriteMode = false;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Konfirmasi Pulihkan Cadangan'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'File: ${p.basename(file.path)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'Versi aplikasi: ${summary.appVersion} (Skema v${summary.schemaVersion})',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const Divider(height: 16),
                  Text('- Petak kebun: ${summary.plotCount}'),
                  Text('- Siklus tanam: ${summary.cycleCount}'),
                  Text('- Bedengan: ${summary.bedCount}'),
                  Text('- Transaksi keuangan: ${summary.transactionCount}'),
                  Text('- Inventaris / Bibit: ${summary.inventoryCount} / ${summary.seedCount}'),
                  Text('- Catatan hama: ${summary.pestCount}'),
                  Text('- Foto dokumentasi: ${summary.photoCount} foto'),
                  const Divider(height: 16),
                  const Text(
                    'Pilih cara pemulihan:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Gabungkan (Aman)'),
                        selected: !overwriteMode,
                        onSelected: (_) =>
                            setDialogState(() => overwriteMode = false),
                      ),
                      ChoiceChip(
                        label: const Text('Timpa Semua Data'),
                        selected: overwriteMode,
                        onSelected: (_) =>
                            setDialogState(() => overwriteMode = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    overwriteMode
                        ? 'Perhatian: Semua data saat ini akan diganti dengan isi file cadangan.'
                        : 'Data baru dari cadangan akan digabungkan dengan data yang ada.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: overwriteMode
                          ? Colors.red.shade700
                          : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(overwriteMode ? 'Ya, Timpa Data' : 'Ya, Gabungkan'),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true) {
        final count = await widget.appState.restoreFromZipSummary(
          summary,
          overwrite: overwriteMode,
        );
        if (!mounted) return;
        setState(() => _loaded = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil memulihkan $count data & ${summary.photoCount} foto!',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('File cadangan tidak valid: $e')),
      );
    }
  }

  Future<void> _showRestoreDialog() async {
    final zipFiles = await ZipBackupService.listAvailableZipBackups();
    if (!mounted) return;
    final pasteCtrl = TextEditingController();
    bool jsonOverwrite = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Pulihkan Data Cadangan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (zipFiles.isNotEmpty) ...[
                  const Text(
                    'File Cadangan .ZIP Ditemukan di HP:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  ...zipFiles.take(8).map((file) {
                    final name = p.basename(file.path);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.folder_zip_outlined, size: 20),
                      title: Text(name, style: const TextStyle(fontSize: 12)),
                      trailing: TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _confirmAndRestoreZipFile(file);
                        },
                        child: const Text('Pilih'),
                      ),
                    );
                  }),
                  const Divider(height: 18),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Belum ada file UbiTrack_Backup_*.zip di folder cadangan/Download HP.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ),
                const Text(
                  'Atau tempel teks Cadangan JSON lama:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: pasteCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: '{"app": "UbiTrack", ...}',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Gabungkan'),
                      selected: !jsonOverwrite,
                      onSelected: (_) =>
                          setDialogState(() => jsonOverwrite = false),
                    ),
                    ChoiceChip(
                      label: const Text('Timpa'),
                      selected: jsonOverwrite,
                      onSelected: (_) =>
                          setDialogState(() => jsonOverwrite = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            FilledButton(
              onPressed: () async {
                final raw = pasteCtrl.text.trim();
                if (raw.isEmpty) return;
                try {
                  final count = await widget.appState.restoreBackupJson(
                    raw,
                    overwrite: jsonOverwrite,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (!mounted) return;
                  setState(() => _loaded = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Berhasil memulihkan $count data UbiTrack!'),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Format JSON tidak valid: $e')),
                  );
                }
              },
              child: const Text('Pulihkan Teks JSON'),
            ),
          ],
        ),
      ),
    );
  }

  /// Konfirmasi ganda sebelum menghapus semua data uji (profil & akun tetap aman).
  Future<void> _confirmClearTestData() async {
    final step1 = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Semua Data Uji?'),
        content: const Text(
          'Tindakan ini akan menghapus:\n'
          '- Semua transaksi keuangan\n'
          '- Semua inventaris & stok bibit\n'
          '- Semua bedengan & foto kebun\n'
          '- Semua catatan hama & riwayat aktivitas\n\n'
          'Data profil petani dan akun login TIDAK ikut terhapus.\n\n'
          'Sangat disarankan untuk membuat cadangan (.zip) terlebih dahulu!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'backup'),
            child: const Text('Cadangkan Dulu'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, 'next'),
            child: const Text('Lanjut Hapus'),
          ),
        ],
      ),
    );

    if (step1 == 'backup') {
      await _backupZipNow();
      return;
    }
    if (step1 != 'next' || !mounted) return;

    final confirmCtrl = TextEditingController();
    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMatch = confirmCtrl.text.trim().toUpperCase() == 'HAPUS';
          return AlertDialog(
            title: const Text('Konfirmasi Terakhir'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ketik kata HAPUS di bawah ini untuk menghapus seluruh data uji secara permanen:',
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ketik HAPUS',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: isMatch ? () => Navigator.pop(ctx, true) : null,
                child: const Text('Ya, Hapus Data Uji'),
              ),
            ],
          );
        },
      ),
    );

    if (step2 == true) {
      await widget.appState.clearTestData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Semua data uji telah dihapus. Profil dan akun login tetap aman.',
          ),
        ),
      );
    }
  }

  Future<void> _syncCloudNow() async {
    setState(() => _syncing = true);
    try {
      await widget.appState.saveCloudConfig(
        url: _supabaseUrlCtrl.text,
        anonKey: _supabaseKeyCtrl.text,
        allowCellularPhotos: _allowCellularPhotos,
      );
      final res = await widget.appState.syncToCloudNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor:
              res.success ? Colors.green.shade800 : Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _syncFromState();
    final farmer = widget.appState.farmer;
    final financeAll = ReportService.summarize(widget.appState.transactions);
    final hasPhoto =
        !kIsWeb && _photoPath != null && File(_photoPath!).existsSync();
    final hasPassword = farmer?.passwordHash.isNotEmpty ?? false;
    final lastBackupStr = widget.appState.lastBackupAt.isEmpty
        ? 'Belum pernah'
        : DateFormat('dd/MM/yyyy HH:mm')
            .format(DateTime.parse(widget.appState.lastBackupAt).toLocal());
    final lastSyncStr = widget.appState.lastSyncedAt.isEmpty
        ? 'Belum pernah'
        : DateFormat('dd/MM/yyyy HH:mm')
            .format(DateTime.parse(widget.appState.lastSyncedAt).toLocal());

    final appBarTitle = switch (widget.initialFocusSection) {
      'backup' => 'Cadangkan & Pulihkan Data',
      'sync' => 'Sinkronisasi Cloud',
      'settings' => 'Pengaturan & Data Uji',
      _ => 'Profil, Laporan & Pengaturan',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle),
        actions: [
          const HelpActionButton(screenKey: 'cadangan'),
          IconButton(
            tooltip: 'Buat & Cetak Laporan PDF/Excel',
            icon: const Icon(Icons.print_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ReportBuilderScreen(appState: widget.appState),
                ),
              );
            },
          ),
          if (hasPassword)
            IconButton(
              tooltip: 'Kunci / Keluar Akun',
              icon: const Icon(Icons.logout),
              onPressed: () => widget.appState.logout(),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. FOTO, DATA DIRI, KONTAK PPL & AKUN LOGIN
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _showPhotoSourceDialog(context),
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: Colors.green.shade100,
                              backgroundImage:
                                  hasPhoto ? FileImage(File(_photoPath!)) : null,
                              child: hasPhoto
                                  ? null
                                  : Icon(
                                      Icons.person,
                                      size: 38,
                                      color: Colors.green.shade800,
                                    ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.green.shade700,
                                child: const Icon(
                                  Icons.camera_alt,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              farmer?.name ?? 'Petani UbiTrack',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Username: @${farmer?.username ?? 'anto'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 28),
                              ),
                              onPressed: () => _showPhotoSourceDialog(context),
                              icon: const Icon(
                                Icons.photo_camera_outlined,
                                size: 16,
                              ),
                              label: const Text('Lihat / Ganti Foto Profil'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  const Text(
                    'Data Diri & Lahan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Lengkap',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _groupCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kelompok Tani',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _villageCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kampung / Kecamatan / Kabupaten',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _landCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Luas Tanah (ha)',
                      helperText:
                          'Total petak tercatat: ${widget.appState.totalPlotsAreaHa.toStringAsFixed(2)} ha',
                      errorText: _landErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_timezone),
                    initialValue: _timezone,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Zona Waktu',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Asia/Jakarta',
                        child: Text('WIB (Waktu Indonesia Barat)'),
                      ),
                      DropdownMenuItem(
                        value: 'Asia/Makassar',
                        child: Text('WITA (Waktu Indonesia Tengah)'),
                      ),
                      DropdownMenuItem(
                        value: 'Asia/Jayapura',
                        child: Text('WIT (Waktu Indonesia Timur)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _timezone = v);
                    },
                  ),
                  const Divider(height: 22),
                  const Text(
                    'Kontak Penyuluh Lapangan (PPL)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pplNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama PPL Setempat',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pplPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor HP / WhatsApp PPL',
                      hintText: 'mis. 0812xxxxxxxx',
                      helperText:
                          'Dipakai oleh tombol "Hubungi PPL" di menu Hama & Penyakit.',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Akun Login (Password Terenkripsi SHA-256)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _usernameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Username Login',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: _obscurePass,
                    decoration: InputDecoration(
                      labelText: hasPassword
                          ? 'Ganti Password (kosongkan jika tetap)'
                          : 'Buat Password Login',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePass
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscurePass = !_obscurePass),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Wajib Login Saat Buka Aplikasi'),
                    subtitle: Text(
                      hasPassword
                          ? 'Password aman tersimpan dalam bentuk hash.'
                          : 'Setel password dulu untuk mengaktifkan.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _requireLogin,
                    onChanged: (v) => setState(() => _requireLogin = v),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => _saveProfile(),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Simpan Profil, Kontak PPL & Akun'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. REPORT SEMUANYA & EKSPOR PDF / EXCEL
          Card(
            color: Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.assessment, color: Colors.green.shade800),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Laporan Akhir Menyeluruh (Semua Data)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  _statRow(
                    'Total Luas Lahan (Petak)',
                    '${widget.appState.totalPlotsAreaHa.toStringAsFixed(2)} ha (${widget.appState.plots.length} petak)',
                  ),
                  _statRow(
                    'Total Siklus Tanam',
                    '${widget.appState.cycles.length} siklus',
                  ),
                  _statRow(
                    'Total Biaya Semua Siklus',
                    ReportService.formatRupiah(financeAll.totalExpense),
                  ),
                  _statRow(
                    'Total Pemasukan Semua Siklus',
                    ReportService.formatRupiah(financeAll.totalIncome),
                  ),
                  _statRow(
                    financeAll.netProfit >= 0
                        ? 'Total Untung Bersih'
                        : 'Total Rugi Bersih',
                    ReportService.formatRupiah(financeAll.netProfit),
                    bold: true,
                  ),
                  const Divider(height: 14),
                  _statRow(
                    'Total Inventaris (${widget.appState.totalInventoryUnits} unit)',
                    ReportService.formatRupiah(
                      widget.appState.totalInventoryValue,
                    ),
                  ),
                  _statRow(
                    'Total Stok Bibit (${widget.appState.totalSeedQuantity} stek)',
                    ReportService.formatRupiah(widget.appState.totalSeedValue),
                  ),
                  _statRow(
                    'Bedengan & Riwayat Aktivitas',
                    '${widget.appState.beds.length} bedengan | ${widget.appState.activityLogs.length} aktivitas',
                  ),
                  _statRow(
                    'Catatan Hama & Penyakit',
                    '${widget.appState.pestLogs.length} catatan',
                  ),
                  _statRow(
                    'Total Dokumentasi Foto',
                    '${widget.appState.totalDocumentationPhotos} foto',
                  ),
                  const SizedBox(height: 14),
                  if (_exporting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                      ),
                      onPressed: _exportFullPdf,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Ekspor Laporan Lengkap ke PDF'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green.shade800,
                      ),
                      onPressed: _exportFullExcel,
                      icon: const Icon(Icons.table_chart),
                      label: const Text(
                        'Ekspor Laporan Lengkap ke Excel (.xlsx)',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. CADANGAN DATA LOKAL (.ZIP DATABASE + FOTO)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.folder_zip, color: Colors.orange.shade800),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Cadangan & Pemulihan Data Lokal (.ZIP)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Cadangan terakhir: $lastBackupStr\n'
                    'Data baru belum dicadangkan: ${widget.appState.unsavedSinceBackupCount} data',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.orange.shade800,
                          ),
                          onPressed: _exporting ? null : _backupZipNow,
                          icon: const Icon(Icons.backup_outlined, size: 18),
                          label: const Text('Cadangkan Data'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showRestoreDialog,
                          icon: const Icon(Icons.restore, size: 18),
                          label: const Text('Pulihkan Data'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Berisi seluruh database + foto dalam 1 file .zip. Kirim ke WhatsApp atau Google Drive agar aman jika HP rusak/hilang.',
                    style: TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. SINKRONISASI CLOUD SUPABASE (OFFLINE-FIRST + RLS)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cloud_sync, color: Colors.blue.shade700),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Sinkronisasi Cloud (Supabase)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${widget.appState.pendingSyncCount} menunggu',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Terakhir tersinkron: $lastSyncStr',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  if (widget.appState.syncConflictLog.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Log konflik terakhir: ${widget.appState.syncConflictLog.first}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.orange.shade900,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _supabaseUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Supabase Project URL',
                      hintText: 'https://xxxx.supabase.co',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _supabaseKeyCtrl,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'Supabase Anon Key',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Izinkan unggah foto lewat data seluler',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Foto otomatis dikompres sebelum diunggah. Nonaktif = khusus Wi-Fi.',
                      style: TextStyle(fontSize: 11),
                    ),
                    value: _allowCellularPhotos,
                    onChanged: (v) => setState(() => _allowCellularPhotos = v),
                  ),
                  if (_syncing)
                    const Center(child: CircularProgressIndicator())
                  else
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                      ),
                      onPressed: _syncCloudNow,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: const Text('Sinkronkan Sekarang'),
                    ),
                  const SizedBox(height: 6),
                  const Text(
                    'Keamanan: URL & Key disimpan lokal (tidak hardcoded). Jalankan docs/supabase_schema.sql di Supabase untuk mengaktifkan tabel + Row Level Security (RLS).',
                    style: TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 5. PENGATURAN NOTIFIKASI & HAPUS DATA UJI
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Pengaturan Aplikasi & Data Uji',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pengingat Jadwal Lokal (H-1 & Hari H)'),
                    subtitle: const Text(
                      'Berjalan 100% offline tanpa internet.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: widget.appState.notificationsEnabled,
                    onChanged: (v) async {
                      if (v) {
                        await NotificationService.instance.requestPermission();
                      }
                      await widget.appState.setNotificationsEnabled(v);
                    },
                  ),
                  const Divider(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                    onPressed: _confirmClearTestData,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Hapus Data Uji (Sisakan Profil & Akun)'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'UbiTrack v${AppConfig.appVersion} • Offline-First + Cloud Ready',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _statRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: bold ? Colors.green.shade900 : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPhotoSourceDialog(BuildContext context) async {
    final currentPhoto = _photoPath;
    final hasPhoto =
        !kIsWeb && currentPhoto != null && File(currentPhoto).existsSync();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.fullscreen),
                title: const Text('Lihat Foto Profil Layar Penuh'),
                onTap: () {
                  Navigator.pop(ctx);
                  PhotoViewerScreen.openSingle(
                    context,
                    path: currentPhoto,
                    title: widget.appState.farmer?.name ?? 'Foto Profil',
                    caption: 'Foto Profil Petani',
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil Foto dari Kamera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickProfilePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih Foto dari Galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _pickProfilePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}
