import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../data/pest_rules_data.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/diagnosis_service.dart';
import '../state/app_state.dart';

class PestScreen extends StatefulWidget {
  final AppState appState;

  const PestScreen({super.key, required this.appState});

  @override
  State<PestScreen> createState() => _PestScreenState();
}

class _PestScreenState extends State<PestScreen> {
  final Set<String> _selectedSymptoms = {};
  final _noteCtrl = TextEditingController();
  final _actionCtrl = TextEditingController();
  final _picker = ImagePicker();

  String? _pickedTempPath;
  String? _manualAiLabel;

  static const _targetPhotosPerClass = 30;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _actionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (file != null && mounted) {
        setState(() => _pickedTempPath = file.path);
      }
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

  Future<void> _saveLog(List<DiagnosisMatch> matches) async {
    final cycle = widget.appState.activeCycle;
    if (cycle == null) return;

    final top = matches.isNotEmpty ? matches.first : null;
    final aiLabel = _manualAiLabel ?? top?.rule.aiLabel ?? 'belum_pasti';
    final suspected = top?.rule.name ?? 'Pengamatan Lapangan (Belum Pasti)';
    final score = top?.scorePercent ?? 0;

    final tempPath = _pickedTempPath;
    String? savedPhotoPath;
    if (tempPath != null) {
      savedPhotoPath = await BackupService.savePestPhotoPermanently(
        sourcePath: tempPath,
        aiLabel: aiLabel,
      );
    }

    await widget.appState.addPestLog(
      cycleId: cycle.id,
      symptomIds: _selectedSymptoms.toList(),
      suspectedPest: suspected,
      matchScore: score,
      photoPath: savedPhotoPath,
      aiLabel: aiLabel,
      actionTaken: _actionCtrl.text,
      note: _noteCtrl.text,
    );

    if (!mounted) return;
    setState(() {
      _selectedSymptoms.clear();
      _pickedTempPath = null;
      _manualAiLabel = null;
      _noteCtrl.clear();
      _actionCtrl.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          savedPhotoPath != null
              ? 'Catatan & foto tersimpan lokal (siap untuk bahan latih AI V2)!'
              : 'Catatan diagnosa hama/penyakit tersimpan.',
        ),
      ),
    );
  }

  Future<void> _exportAiDatasetManifest() async {
    final photoLogs =
        widget.appState.pestLogs.where((l) => l.photoPath != null).toList();
    final manifest = {
      'app': 'SiKong AI Dataset Manifest',
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'target_per_class': _targetPhotosPerClass,
      'total_labeled_photos': photoLogs.length,
      'samples': photoLogs
          .map((l) => {
                'id': l.id,
                'label': l.aiLabel,
                'suspected_pest': l.suspectedPest,
                'observed_at': l.observedAt.toIso8601String(),
                'photo_path': l.photoPath,
                'symptoms': l.symptomIds,
                'note': l.note,
              })
          .toList(),
    };
    final jsonStr = const JsonEncoder.withIndent('  ').convert(manifest);
    final tag = DateFormat('yyyyMMdd').format(DateTime.now());
    await BackupService.shareFileContent(
      filename: 'sikong_ai_dataset_manifest_$tag.json',
      content: jsonStr,
      message: 'Manifest Dataset Foto AI SiKong (${photoLogs.length} foto).',
    );
  }

  @override
  Widget build(BuildContext context) {
    final cycle = widget.appState.activeCycle;
    final logs = cycle == null
        ? <PestLog>[]
        : widget.appState.pestLogsForCycle(cycle.id);
    final totalAiPhotos =
        widget.appState.pestLogs.where((l) => l.photoPath != null).length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Hama, Penyakit & Foto AI'),
          bottom: TabBar(
            tabs: [
              const Tab(icon: Icon(Icons.search), text: 'Diagnosa Gejala'),
              Tab(
                icon: const Icon(Icons.photo_library_outlined),
                text: 'Dataset AI ($totalAiPhotos)',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildDiagnosisTab(cycle),
            _buildHistoryTab(logs, totalAiPhotos),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosisTab(PlantingCycle? cycle) {
    final matches = DiagnosisService.diagnose(_selectedSymptoms);
    final topLabel = matches.isNotEmpty ? matches.first.rule.aiLabel : null;
    final currentTemp = _pickedTempPath;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '1. Pilih gejala yang terlihat di kebun:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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
          '2. Dugaan Awal & Penanganan:',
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
              'Catatan: Hasil ini merupakan dugaan awal berbasis gejala, bukan keputusan akhir. Foto tanaman dan diskusikan dengan PPL bila serangan meluas.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          ...matches.take(3).map(_buildMatchCard),
        ],
        const Divider(height: 24),
        const Text(
          '3. Ambil Foto Tanaman (Tabungan Dataset AI V2):',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 6),
        const Text(
          'Foto yang disimpan di sini akan diberi label gejala dan tersimpan lokal di HP untuk melatih model AI TFLite deteksi penyakit di V2.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Kamera'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_outlined),
                label: const Text('Galeri'),
              ),
            ),
          ],
        ),
        if (currentTemp != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: kIsWeb
                ? const ListTile(
                    leading: Icon(Icons.image),
                    title: Text('Foto terpilih'),
                  )
                : Image.file(
                    File(currentTemp),
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
          ),
        ],
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey(_manualAiLabel ?? topLabel ?? 'belum_pasti'),
          initialValue: _manualAiLabel ?? topLabel ?? 'belum_pasti',
          decoration: const InputDecoration(
            labelText: 'Label Foto untuk AI',
            border: OutlineInputBorder(),
          ),
          items: [
            ...kPestRules.map(
              (r) => DropdownMenuItem(
                value: r.aiLabel,
                child: Text('${r.name} (${r.aiLabel})'),
              ),
            ),
            const DropdownMenuItem(
              value: 'sehat',
              child: Text('Tanaman Sehat (pembanding AI)'),
            ),
            const DropdownMenuItem(
              value: 'belum_pasti',
              child: Text('Belum Pasti (perlu cek PPL)'),
            ),
          ],
          onChanged: (v) => setState(() => _manualAiLabel = v),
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
                  (_selectedSymptoms.isEmpty && _pickedTempPath == null))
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    rule.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Chip(
                  backgroundColor: Colors.red.shade50,
                  label: Text(
                    'Cocok ~${match.scorePercent}%',
                    style: TextStyle(
                      color: Colors.red.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            Text(rule.summary, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            const Text(
              'Langkah Penanganan:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            ...rule.actions.map(
              (a) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('• $a', style: const TextStyle(fontSize: 12)),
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

  Widget _buildHistoryTab(List<PestLog> logs, int totalAiPhotos) {
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');
    final countsByLabel = <String, int>{};
    for (final l in widget.appState.pestLogs) {
      if (l.photoPath != null) {
        countsByLabel[l.aiLabel] = (countsByLabel[l.aiLabel] ?? 0) + 1;
      }
    }

    final trackedClasses = [
      ...kPestRules.map((r) => (label: r.aiLabel, title: r.name)),
      (label: 'sehat', title: 'Tanaman Sehat'),
    ];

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
                Row(
                  children: [
                    Icon(Icons.auto_awesome, color: Colors.green.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Progres Kesiapan Dataset AI ($totalAiPhotos foto)',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Target awal: 30 foto per kategori dari kebun lokal agar model TFLite akurat tanpa internet.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 10),
                ...trackedClasses.map((cls) {
                  final count = countsByLabel[cls.label] ?? 0;
                  final ratio = (count / _targetPhotosPerClass).clamp(0.0, 1.0);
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
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '$count / $_targetPhotosPerClass',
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
                  onPressed: totalAiPhotos == 0 ? null : _exportAiDatasetManifest,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Ekspor Manifest Dataset AI (JSON)'),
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
            final photoPath = log.photoPath;
            final File? photoFile =
                (!kIsWeb && photoPath != null && File(photoPath).existsSync())
                    ? File(photoPath)
                    : null;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photoFile != null)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      child: Image.file(
                        photoFile,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ListTile(
                    title: Text(
                      log.suspectedPest,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${dateFmt.format(log.observedAt)} • Label AI: ${log.aiLabel}'
                      '${log.matchScore > 0 ? ' (${log.matchScore}%)' : ''}'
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
