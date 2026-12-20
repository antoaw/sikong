import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../config/app_config.dart';
import '../data/pest_rules_data.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/diagnosis_service.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/donut_chart_widget.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';
import '../widgets/photo_gallery_widgets.dart';

class PestScreen extends StatefulWidget {
  final AppState appState;
  final int initialTabIndex;

  const PestScreen({
    super.key,
    required this.appState,
    this.initialTabIndex = 0,
  });

  @override
  State<PestScreen> createState() => _PestScreenState();
}

class _PestScreenState extends State<PestScreen> {
  final Set<String> _selectedSymptoms = {};
  final _noteCtrl = TextEditingController();
  final _actionCtrl = TextEditingController();
  final _plantAgeCtrl = TextEditingController();
  final _symptomAgeCtrl = TextEditingController(text: '1');

  List<PhotoAttachment> _pickedPhotos = [];
  String _manualLabel = '';
  String _plantPart = 'Daun';
  String _weather = 'Cerah';
  bool _ageInitialized = false;

  static const _plantParts = ['Daun', 'Batang', 'Akar/Umbi', 'Kebun'];
  static const _weathers = ['Cerah', 'Mendung', 'Hujan', 'Kemarau Panas'];

  @override
  void dispose() {
    _noteCtrl.dispose();
    _actionCtrl.dispose();
    _plantAgeCtrl.dispose();
    _symptomAgeCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveLog(List<DiagnosisMatch> matches) async {
    final cycle = widget.appState.activeCycle;
    if (cycle == null) return;

    final top = matches.isNotEmpty ? matches.first : null;
    final suspected = top?.rule.name ?? 'Pengamatan Lapangan (Belum Pasti)';
    final score = top?.scorePercent ?? 0;
    final folderPrefix =
        _manualLabel.isNotEmpty ? _manualLabel : 'pengamatan';

    final savedPhotos = await BackupService.persistPhotoAttachments(
      photos: _pickedPhotos,
      subfolder: 'sikong_ai_photos',
      prefix: folderPrefix,
    );

    final plantAge = int.tryParse(_plantAgeCtrl.text.trim()) ??
        (cycle.ageInDays > 0 ? cycle.ageInDays : 0);
    final symptomAge = int.tryParse(_symptomAgeCtrl.text.trim()) ?? 0;

    await widget.appState.addPestLog(
      cycleId: cycle.id,
      symptomIds: _selectedSymptoms.toList(),
      suspectedPest: suspected,
      matchScore: score,
      photoPath: savedPhotos.isNotEmpty ? savedPhotos.first.path : null,
      photos: savedPhotos,
      manualLabel: _manualLabel,
      plantPart: _plantPart,
      plantAgeDays: plantAge < 0 ? 0 : plantAge,
      weather: _weather,
      symptomAgeDays: symptomAge < 0 ? 0 : symptomAge,
      actionTaken: _actionCtrl.text,
      note: _noteCtrl.text,
    );

    if (!mounted) return;
    setState(() {
      _selectedSymptoms.clear();
      _pickedPhotos = [];
      _manualLabel = '';
      _noteCtrl.clear();
      _actionCtrl.clear();
      _symptomAgeCtrl.text = '1';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          savedPhotos.isNotEmpty
              ? 'Catatan & ${savedPhotos.length} foto tersimpan lokal.'
              : 'Catatan diagnosa hama/penyakit tersimpan.',
        ),
      ),
    );
  }

  Future<void> _contactPpl(List<DiagnosisMatch> matches) async {
    final phone = widget.appState.pplPhone.trim();
    if (phone.isEmpty) {
      await _showQuickSetPplDialog();
      return;
    }
    final topName = matches.isNotEmpty
        ? matches.first.rule.name
        : 'Pengamatan hama/penyakit';
    final farmerName = widget.appState.farmer?.name ?? 'Petani';
    final village = widget.appState.farmer?.village ?? '';
    final msg =
        'Halo Pak/Bu PPL${widget.appState.pplName.isNotEmpty ? ' ${widget.appState.pplName}' : ''}, '
        'saya $farmerName${village.isNotEmpty ? ' ($village)' : ''}. '
        'Di kebun singkong kami ada gejala mengarah ke $topName '
        '(bagian: $_plantPart, umur tanaman: ${_plantAgeCtrl.text.isEmpty ? '-' : '${_plantAgeCtrl.text} HST'}, '
        'cuaca: $_weather). Mohon arahan penanganannya.';

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.chat, color: Color(0xFF128C7E)),
              title: Text(
                'WhatsApp PPL (${widget.appState.pplName.isEmpty ? phone : widget.appState.pplName})',
              ),
              subtitle: Text(phone),
              onTap: () {
                Navigator.pop(ctx);
                BackupService.openWhatsAppChat(phone: phone, message: msg);
              },
            ),
            ListTile(
              leading: const Icon(Icons.call, color: Colors.blue),
              title: const Text('Telepon Langsung PPL'),
              subtitle: Text(phone),
              onTap: () {
                Navigator.pop(ctx);
                BackupService.openPhoneCall(phone);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah Nomor PPL'),
              onTap: () {
                Navigator.pop(ctx);
                _showQuickSetPplDialog();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQuickSetPplDialog() async {
    final nameCtrl = TextEditingController(text: widget.appState.pplName);
    final phoneCtrl = TextEditingController(text: widget.appState.pplPhone);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan Kontak PPL Setempat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Penyuluh (PPL)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor HP / WhatsApp PPL',
                hintText: '08xxxxxxxxxx',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              await widget.appState.savePplContact(
                name: nameCtrl.text,
                phone: phoneCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportDatasetManifest() async {
    final target = widget.appState.datasetTargetPerClass;
    final photoLogs = widget.appState.pestLogs
        .where((l) => l.allPhotos.isNotEmpty)
        .toList();

    final classes = <String>[
      'sehat',
      ...kPestRules.map((r) => r.aiLabel),
      'belum_pasti',
    ];
    final countsByClass = <String, int>{for (final c in classes) c: 0};
    final samples = <Map<String, dynamic>>[];

    for (final log in photoLogs) {
      final cls = log.manualLabel.trim().isNotEmpty
          ? log.manualLabel.trim()
          : 'belum_pasti';
      countsByClass[cls] = (countsByClass[cls] ?? 0) + log.allPhotos.length;
      for (final att in log.allPhotos) {
        final relPath = 'photos/$cls/${p.basename(att.path)}';
        samples.add({
          'log_id': log.id,
          'manual_label': cls,
          'suspected_pest': log.suspectedPest,
          'observed_at': log.observedAt.toIso8601String(),
          'taken_at': att.takenAt.toIso8601String(),
          'relative_path': relPath,
          'caption': att.caption,
          'plant_part': log.plantPart,
          'plant_age_days': log.plantAgeDays,
          'weather': log.weather,
          'symptom_age_days': log.symptomAgeDays,
          'symptoms': log.symptomIds,
          'note': log.note,
        });
      }
    }

    final manifest = {
      'app': AppConfig.appName,
      'app_version': AppConfig.appVersion,
      'manifest_schema_version': 2,
      'ai_model_enabled': AppConfig.aiModelEnabled,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'target_per_class': target,
      'classes': classes,
      'counts_per_class': countsByClass,
      'total_photos': samples.length,
      'samples': samples,
    };
    final jsonStr = const JsonEncoder.withIndent('  ').convert(manifest);
    final tag = DateFormat('yyyyMMdd').format(DateTime.now());
    await BackupService.shareFileContent(
      filename: 'sikong_dataset_manifest_$tag.json',
      content: jsonStr,
      message: 'Manifest Dataset Foto Kebun UbiTrack (${samples.length} foto).',
    );
  }

  Future<void> _showEditTargetDialog() async {
    final ctrl = TextEditingController(
      text: widget.appState.datasetTargetPerClass.toString(),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Target Foto per Kategori'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Target jumlah foto per kelas',
            helperText: 'Disarankan 100 foto per kategori untuk pelatihan model',
            helperMaxLines: 2,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final val = int.tryParse(ctrl.text.trim()) ?? 100;
              await widget.appState.setDatasetTargetPerClass(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cycle = widget.appState.activeCycle;
    if (!_ageInitialized && cycle != null) {
      _ageInitialized = true;
      _plantAgeCtrl.text = (cycle.ageInDays > 0 ? cycle.ageInDays : 0).toString();
    }
    final logs = cycle == null
        ? <PestLog>[]
        : widget.appState.pestLogsForCycle(cycle.id);
    final totalDatasetPhotos = widget.appState.pestLogs
        .fold<int>(0, (sum, l) => sum + l.allPhotos.length);

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Hama, Penyakit & Dataset Foto'),
          actions: [
            ExcelQuickActionButton(
              appState: widget.appState,
              type: ImportDataType.hama,
            ),
            const HelpActionButton(screenKey: 'scan'),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(icon: Icon(Icons.search), text: 'Diagnosa Gejala'),
              Tab(
                icon: const Icon(Icons.photo_library_outlined),
                text: 'Dataset Foto ($totalDatasetPhotos)',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildDiagnosisTab(cycle),
            _buildHistoryTab(logs, totalDatasetPhotos),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosisTab(PlantingCycle? cycle) {
    final matches = DiagnosisService.diagnose(_selectedSymptoms);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const CollapsibleGuideBanner(
          title: 'Cara Diagnosa Gejala & Impor Banyak Foto via ZIP',
          steps: [
            'Centang gejala yang terlihat di daun/batang/umbi untuk melihat dugaan awal & saran penanganan.',
            'Pilih Label Manual secara jujur (tidak ada klaim AI sebelum model dipasang) dan konfirmasikan ke PPL bila ragu.',
            'Ingin memasukkan banyak foto & keterangan sekaligus? Ketuk ikon Excel di pojok atas lalu impor 1 file .zip berisi Excel + foto!',
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          '1. Pilih gejala yang terlihat di kebun:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const GlossaryText(
          'Catat gejala beserta umur tanaman (HST), cek guludan bila busuk akar, dan konfirmasikan dugaan awal ke PPL.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        ...kSymptomOptions.map((symptom) {
          final checked = _selectedSymptoms.contains(symptom.id);
          return CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: checked,
            title: Text(symptom.label, style: const TextStyle(fontSize: 13)),
            subtitle: Text(
              symptom.part,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            onChanged: (v) {
              setState(() {
                if (v == true) {
                  _selectedSymptoms.add(symptom.id);
                } else {
                  _selectedSymptoms.remove(symptom.id);
                }
              });
            },
          );
        }),
        const Divider(height: 24),
        const Text(
          '2. Dugaan Awal Berdasarkan Gejala & Penanganan:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        if (matches.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Centang minimal 1 gejala di atas untuk melihat dugaan hama/penyakit dan saran penanganannya.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          )
        else ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: const Text(
              'Catatan: Dugaan ini berdasarkan pencocokan gejala yang Anda pilih, bukan deteksi otomatis. Diskusikan dengan PPL bila serangan meluas.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          ...matches.take(3).map(_buildMatchCard),
          const SizedBox(height: 6),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF128C7E),
            ),
            onPressed: () => _contactPpl(matches),
            icon: const Icon(Icons.support_agent),
            label: Text(
              widget.appState.pplPhone.isEmpty
                  ? 'Hubungi PPL (Simpan Nomor PPL)'
                  : 'Hubungi PPL via WhatsApp / Telepon',
            ),
          ),
        ],
        const Divider(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                '3. Dokumentasi Foto & Metadata Kebun:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            if (widget.appState.hidePhotoGuide)
              TextButton(
                onPressed: () => widget.appState.setHidePhotoGuide(false),
                child: const Text('Panduan Foto'),
              ),
          ],
        ),
        if (!widget.appState.hidePhotoGuide) ...[
          const SizedBox(height: 6),
          Card(
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.camera_enhance_outlined,
                          size: 18, color: Colors.blue.shade800),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Panduan Foto Jelas (bisa ditutup)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup panduan',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () =>
                            widget.appState.setHidePhotoGuide(true),
                      ),
                    ],
                  ),
                  const Text(
                    '- Jarak kamera sekitar 30 cm dari bagian tanaman.\n'
                    '- Cahaya cukup dan tidak tertutup bayangan.\n'
                    '- Fokus langsung pada gejala.\n'
                    '- Ambil foto sisi atas DAN sisi bawah daun.\n'
                    '- Jangan sampai tangan menutupi gejala & pakai latar sederhana.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        MultiPhotoEditorField(
          photos: _pickedPhotos,
          label: 'Foto Gejala / Tanaman (bisa banyak sudut)',
          captionSuggestions: const [
            'Daun atas',
            'Bawah daun',
            'Batang',
            'Umbi / akar',
            'Tanaman sehat',
          ],
          onChanged: (next) => setState(() => _pickedPhotos = next),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(_manualLabel),
          initialValue: _manualLabel,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Label Manual (dipilih petani)',
            helperText:
                'Pilih kategori sesuai pengamatan Anda untuk merapikan koleksi foto.',
            helperMaxLines: 2,
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Belum diberi label manual'),
            ),
            const DropdownMenuItem(
              value: 'sehat',
              child: Text('Tanaman Sehat (wajib sebagai pembanding)'),
            ),
            ...kPestRules.map(
              (r) => DropdownMenuItem(
                value: r.aiLabel,
                child: Text(r.name, overflow: TextOverflow.ellipsis),
              ),
            ),
            const DropdownMenuItem(
              value: 'belum_pasti',
              child: Text('Belum Pasti (perlu cek PPL)'),
            ),
          ],
          onChanged: (v) => setState(() => _manualLabel = v ?? ''),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey(_plantPart),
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
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey(_weather),
                initialValue: _weather,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Cuaca Saat Ini',
                  border: OutlineInputBorder(),
                ),
                items: _weathers
                    .map(
                      (w) => DropdownMenuItem(
                        value: w,
                        child: Text(w, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _weather = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _plantAgeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Umur Tanaman (HST)',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _symptomAgeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Umur Gejala (hari)',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _actionCtrl,
          decoration: const InputDecoration(
            labelText: 'Tindakan yang dilakukan (opsional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _noteCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Catatan kondisi tanaman (opsional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: (cycle == null ||
                  (_selectedSymptoms.isEmpty &&
                      _pickedPhotos.isEmpty &&
                      _manualLabel.isEmpty))
              ? null
              : () => _saveLog(matches),
          icon: const Icon(Icons.save_outlined),
          label: const Text('Simpan Catatan & Foto Lokal'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildMatchCard(DiagnosisMatch match) {
    final rule = match.rule;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rule.name} (${rule.category})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(rule.summary, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            const Text(
              'Langkah Penanganan:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            ...rule.actions.map(
              (a) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('- $a', style: const TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pencegahan: ${rule.prevention}',
              style: const TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTab(List<PestLog> logs, int totalDatasetPhotos) {
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');
    final targetPerClass = widget.appState.datasetTargetPerClass;
    final countsByLabel = <String, int>{};
    for (final l in widget.appState.pestLogs) {
      final photoCount = l.allPhotos.length;
      if (photoCount > 0 && l.manualLabel.trim().isNotEmpty) {
        final key = l.manualLabel.trim();
        countsByLabel[key] = (countsByLabel[key] ?? 0) + photoCount;
      }
    }

    final trackedClasses = [
      (label: 'sehat', title: 'Tanaman Sehat (Wajib)'),
      ...kPestRules.map((r) => (label: r.aiLabel, title: r.name)),
    ];

    final totalTarget = trackedClasses.length * targetPerClass;
    final totalLabeled = trackedClasses.fold<int>(
      0,
      (s, c) => s + (countsByLabel[c.label] ?? 0),
    );
    final overallPct = totalTarget > 0
        ? ((totalLabeled / totalTarget) * 100).clamp(0, 100).round()
        : 0;
    final remaining = (totalTarget - totalLabeled).clamp(0, totalTarget);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DonutChartWidget(
                  slices: [
                    DonutSlice(
                      id: 'collected',
                      label: 'Terkumpul (Berlabel)',
                      value: totalLabeled.toDouble(),
                      color: Colors.green.shade700,
                      valueText: '$totalLabeled foto',
                    ),
                    DonutSlice(
                      id: 'remaining',
                      label: 'Sisa Target',
                      value: remaining.toDouble(),
                      color: Colors.grey.shade400,
                      valueText: '$remaining foto',
                    ),
                  ],
                  centerTitle: '$overallPct%',
                  centerSubtitle: '$totalLabeled / $totalTarget',
                  size: 108,
                  strokeWidth: 16,
                  compact: true,
                  emptyMessage:
                      'Belum ada foto dataset berlabel. Gunakan tombol SCAN untuk memotret.',
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Icon(Icons.collections_bookmark,
                        color: Colors.green.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Progres Koleksi Dataset Foto ($totalDatasetPhotos foto)',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _showEditTargetDialog,
                      child: Text('Target: $targetPerClass'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  AppConfig.aiModelEnabled
                      ? 'Model deteksi lokal aktif.'
                      : 'Model deteksi otomatis belum dipasang. Foto diberi Label Manual oleh petani untuk bahan pelatihan di komputer.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 10),
                ...trackedClasses.map((cls) {
                  final count = countsByLabel[cls.label] ?? 0;
                  final ratio = (count / targetPerClass).clamp(0.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                cls.title,
                                style: const TextStyle(fontSize: 11.5),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '$count / $targetPerClass',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed:
                      totalDatasetPhotos == 0 ? null : _exportDatasetManifest,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Ekspor Manifest Dataset (JSON)'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (logs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Belum ada riwayat pengamatan hama/penyakit di siklus ini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          ...logs.map((log) {
            final logPhotos = log.allPhotos;
            final labelDisplay = log.manualLabel.isEmpty
                ? 'Belum diberi label manual'
                : log.manualLabel;
            final metaParts = <String>[
              if (log.plantPart.isNotEmpty) log.plantPart,
              if (log.plantAgeDays > 0) '${log.plantAgeDays} HST',
              if (log.weather.isNotEmpty) log.weather,
              if (log.symptomAgeDays > 0) 'Gejala ${log.symptomAgeDays} hr',
            ];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (logPhotos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                      child: PhotoThumbnailStrip(
                        photos: logPhotos,
                        title: '${log.suspectedPest} ($labelDisplay)',
                        size: 92,
                      ),
                    ),
                  ListTile(
                    title: Text(
                      log.suspectedPest,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${dateFmt.format(log.observedAt)} | Label manual: $labelDisplay'
                      '${metaParts.isNotEmpty ? '\n${metaParts.join(' • ')}' : ''}'
                      '${log.actionTaken.isNotEmpty ? '\nTindakan: ${log.actionTaken}' : ''}'
                      '${log.note.isNotEmpty ? '\nCatatan: ${log.note}' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.grey),
                      onPressed: () => widget.appState.deletePestLog(log.id),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
