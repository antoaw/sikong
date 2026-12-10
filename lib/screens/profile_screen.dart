import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../widgets/photo_gallery_widgets.dart';

class ProfileScreen extends StatefulWidget {
  final AppState appState;

  const ProfileScreen({super.key, required this.appState});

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
  final _supabaseUrlCtrl = TextEditingController();
  final _supabaseKeyCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _timezone = 'Asia/Makassar';
  bool _requireLogin = false;
  bool _obscurePass = true;
  bool _obscureKey = true;
  String? _photoPath;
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
    _supabaseUrlCtrl.text = widget.appState.supabaseUrl;
    _supabaseKeyCtrl.text = widget.appState.supabaseAnonKey;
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
    final land = double.tryParse(_landCtrl.text.replaceAll(',', '.')) ?? 0.5;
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
      name: _nameCtrl.text.isEmpty ? 'Petani SiKong' : _nameCtrl.text,
      farmerGroup: _groupCtrl.text,
      village: _villageCtrl.text,
      timezone: _timezone,
      totalLandHa: land < 0 ? 0 : land,
      photoPath: _photoPath,
      username: _usernameCtrl.text,
      newPassword: newPass.isEmpty ? null : newPass,
      requireLogin: _requireLogin,
    );

    if (!mounted) return;
    _passwordCtrl.clear();
    if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil & pengaturan akun tersimpan!')),
      );
    }
  }

  Future<void> _exportFullPdf() async {
    final farmer = widget.appState.farmer;
    if (farmer == null) return;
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
      );
      await widget.appState.logActivity(
        category: 'sistem',
        action: 'ekspor',
        title: 'Ekspor Laporan Lengkap PDF',
      );
      final tag = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      await BackupService.shareBinaryFile(
        filename: 'SiKong_Laporan_Lengkap_$tag.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
        message: 'Laporan Akhir Menyeluruh SiKong — ${farmer.name}',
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
      final tag = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      await BackupService.shareBinaryFile(
        filename: 'SiKong_Laporan_Lengkap_$tag.xlsx',
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        message: 'Laporan Akhir Menyeluruh Excel (.xlsx) SiKong — ${farmer.name}',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _backupJsonAndSnapshot() async {
    final json = await widget.appState.exportBackupJson();
    final tag = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final filename = 'sikong_backup_$tag.json';
    await BackupService.saveLocalBackupSnapshot(
      filename: filename,
      jsonContent: json,
    );
    await BackupService.shareFileContent(
      filename: filename,
      content: json,
      message:
          'Backup lengkap SiKong ($tag). File juga otomatis tersimpan lokal untuk Restore 1 klik.',
    );
  }

  Future<void> _showRestoreDialog() async {
    final snapshots = await BackupService.listLocalBackupSnapshots();
    if (!mounted) return;
    final pasteCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore / Pulihkan Backup JSON'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (snapshots.isNotEmpty) ...[
                const Text(
                  'Snapshot Backup Tersimpan di HP:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                ...snapshots.take(5).map((file) {
                  final name = p.basename(file.path);
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history, size: 20),
                    title: Text(name, style: const TextStyle(fontSize: 12)),
                    trailing: TextButton(
                      onPressed: () async {
                        try {
                          final content = await file.readAsString();
                          final count =
                              await widget.appState.restoreBackupJson(content);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (!mounted) return;
                          setState(() => _loaded = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Berhasil memulihkan $count data dari $name!',
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Gagal restore: $e')),
                          );
                        }
                      },
                      child: const Text('Pulihkan'),
                    ),
                  );
                }),
                const Divider(height: 20),
              ],
              const Text(
                'Atau tempel isi teks Backup JSON (mis. dari WhatsApp / HP lama):',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: pasteCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: '{"app": "SiKong", ...}',
                  border: OutlineInputBorder(),
                ),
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
                final count = await widget.appState.restoreBackupJson(raw);
                if (ctx.mounted) Navigator.pop(ctx);
                if (!mounted) return;
                setState(() => _loaded = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Berhasil memulihkan $count data SiKong!'),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Format JSON tidak valid: $e')),
                );
              }
            },
            child: const Text('Pulihkan dari Teks'),
          ),
        ],
      ),
    );
  }

  Future<void> _syncCloudNow() async {
    setState(() => _syncing = true);
    try {
      await widget.appState.saveCloudConfig(
        url: _supabaseUrlCtrl.text,
        anonKey: _supabaseKeyCtrl.text,
      );
      final res = await widget.appState.syncToCloudNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: res.success ? Colors.green.shade800 : Colors.red.shade700,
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil, Laporan & Cloud'),
        actions: [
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
          // 1. FOTO & DATA DIRI + AKUN LOGIN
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
                              farmer?.name ?? 'Petani SiKong',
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
                              label: const Text('Ganti Foto Profil'),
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _landCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Luas Tanah (ha)',
                            helperText:
                                'Total petak: ${widget.appState.totalPlotsAreaHa.toStringAsFixed(2)} ha',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_timezone),
                          initialValue: _timezone,
                          decoration: const InputDecoration(
                            labelText: 'Zona Waktu',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Asia/Jakarta',
                              child: Text('WIB'),
                            ),
                            DropdownMenuItem(
                              value: 'Asia/Makassar',
                              child: Text('WITA'),
                            ),
                            DropdownMenuItem(
                              value: 'Asia/Jayapura',
                              child: Text('WIT'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _timezone = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Akun Login',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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
                          ? 'Password sudah disetel.'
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
                    label: const Text('Simpan Data Profil & Akun'),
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
                    'Total Stok Bibit (${widget.appState.totalSeedQuantity} bibit)',
                    ReportService.formatRupiah(widget.appState.totalSeedValue),
                  ),
                  _statRow(
                    'Anggota Kelompok Tani',
                    '${widget.appState.groupMembers.length + 1} petani (${widget.appState.totalGroupAreaHa.toStringAsFixed(2)} ha)',
                  ),
                  _statRow(
                    'Bedengan & Riwayat Aktivitas',
                    '${widget.appState.beds.length} bedengan • ${widget.appState.activityLogs.length} aktivitas',
                  ),
                  _statRow(
                    'Catatan Hama & Foto AI',
                    '${widget.appState.pestLogs.length} catatan',
                  ),
                  _statRow(
                    'Total Dokumentasi Foto',
                    '${widget.appState.totalDocumentationPhotos} foto (masuk PDF)',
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
                      label:
                          const Text('Ekspor Laporan Lengkap ke Excel (.xlsx)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. SINKRONISASI CLOUD SUPABASE (V2 READY)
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
                          '${widget.appState.pendingSyncCount} pending',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.appState.lastSyncedAt.isEmpty
                        ? 'Belum pernah sinkron. Tetap berjalan 100% offline sampai Anda mengisi URL & Key Supabase.'
                        : 'Sinkron terakhir: ${widget.appState.lastSyncedAt}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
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
                  const SizedBox(height: 10),
                  if (_syncing)
                    const Center(child: CircularProgressIndicator())
                  else
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                      ),
                      onPressed: _syncCloudNow,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: const Text('Simpan & Sinkronkan ke Cloud'),
                    ),
                  const SizedBox(height: 6),
                  const Text(
                    'Panduan: Buat proyek gratis di supabase.com, jalankan file supabase/schema.sql di SQL Editor, lalu tempel URL & Anon Key di atas.',
                    style: TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. BACKUP & RESTORE JSON + NOTIFIKASI
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Backup, Restore & Notifikasi HP',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _backupJsonAndSnapshot,
                          icon: const Icon(Icons.backup_outlined, size: 18),
                          label: const Text('Backup JSON'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showRestoreDialog,
                          icon: const Icon(Icons.restore, size: 18),
                          label: const Text('Restore JSON'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await NotificationService.instance
                          .requestPermission();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Izin notifikasi pengingat aktif!'
                                : 'Aktifkan izin notifikasi di pengaturan HP.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Aktifkan Izin Notifikasi HP'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'SiKong v1.4.0 • Offline-First + Cloud Ready',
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
