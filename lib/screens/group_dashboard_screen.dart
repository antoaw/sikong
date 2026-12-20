import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/calculator_service.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/help_action_button.dart';

class GroupDashboardScreen extends StatelessWidget {
  final AppState appState;

  const GroupDashboardScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final farmer = appState.farmer;
        final members = appState.groupMembers;
        final totalAreaHa = appState.totalGroupAreaHa;
        final groupCalc = CalculatorService.calculate(areaHa: totalAreaHa);
        final ownEstTon = appState.totalPlotsAreaHa * 20.0;
        final membersEstTon = members.fold<double>(
          0,
          (sum, m) =>
              sum +
              (m.estimatedHarvestTon > 0
                  ? m.estimatedHarvestTon
                  : m.areaHa * 20.0),
        );
        final totalEstTon = ownEstTon + membersEstTon;
        final dateFmt = DateFormat('dd MMM yyyy');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Dashboard Kelompok Tani'),
            actions: [
              ExcelQuickActionButton(
                appState: appState,
                type: ImportDataType.kelompokTani,
              ),
              const HelpActionButton(screenKey: 'beranda'),
              IconButton(
                tooltip: 'Bagikan Rekap Kelompok ke WA / PPL',
                icon: const Icon(Icons.share),
                onPressed: () {
                  final text = _buildGroupShareText(
                    groupName: farmer?.farmerGroup ?? 'Kelompok Tani',
                    ownerName: farmer?.name ?? 'Ketua',
                    ownAreaHa: appState.totalPlotsAreaHa,
                    members: members,
                    totalAreaHa: totalAreaHa,
                    calc: groupCalc,
                    totalEstTon: totalEstTon,
                  );
                  BackupService.shareToWhatsApp(text);
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showMemberDialog(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Tambah Anggota'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        farmer?.farmerGroup.isNotEmpty == true
                            ? farmer!.farmerGroup
                            : 'Kelompok Tani Singkong',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: Colors.green.shade900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Total Petani: ${members.length + 1} orang '
                        '(Anda + ${members.length} anggota)',
                        style: const TextStyle(fontSize: 13),
                      ),
                      const Divider(height: 18),
                      _row(
                        'Total Luas Lahan Gabungan',
                        '${totalAreaHa.toStringAsFixed(2)} ha',
                        bold: true,
                      ),
                      _row(
                        'Estimasi Panen Gabungan',
                        '±${totalEstTon.toStringAsFixed(1)} ton umbi',
                        bold: true,
                      ),
                      _row(
                        'Total Kebutuhan Stek Bibit',
                        '${groupCalc.totalMinCuttings} – ${groupCalc.totalMaxCuttings} stek',
                      ),
                      const Divider(height: 18),
                      const Text(
                        'Rekap Kebutuhan Pupuk Gabungan (Ajuan PPL / Subsidi):',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _row('• Urea', '${groupCalc.ureaKg.round()} kg'),
                      _row('• SP-36', '${groupCalc.sp36Kg.round()} kg'),
                      _row('• KCl', '${groupCalc.kclKg.round()} kg'),
                      _row(
                        '• Dolomit',
                        '${groupCalc.dolomiteMinKg.round()} – ${groupCalc.dolomiteMaxKg.round()} kg',
                      ),
                      _row(
                        '• Pupuk Kandang',
                        '${groupCalc.manureMinTon.toStringAsFixed(1)} – ${groupCalc.manureMaxTon.toStringAsFixed(1)} ton',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Daftar Anggota Kelompok Tani',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Card(
                color: Colors.blue.shade50,
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(
                    '${farmer?.name ?? 'Anda'} (Pemilik Akun)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Luas: ${appState.totalPlotsAreaHa.toStringAsFixed(2)} ha • '
                    '${appState.plots.length} petak tercatat',
                  ),
                ),
              ),
              if (members.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Belum ada anggota lain dicatat.\nTekan "Tambah Anggota" untuk menghitung total kebutuhan pupuk dan estimasi panen bersama.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ...members.map((m) {
                  final estTon = m.estimatedHarvestTon > 0
                      ? m.estimatedHarvestTon
                      : m.areaHa * 20.0;
                  return Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      onTap: () => _showMemberDialog(context, existing: m),
                      title: Text(
                        '${m.memberName} (${m.areaHa} ha)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Varietas: ${m.variety} • Tanam: ${dateFmt.format(m.plantingDate)}\n'
                        'Est. Panen: ${dateFmt.format(m.estimatedHarvestDate)} (±${estTon.toStringAsFixed(1)} ton)'
                        '${m.note.isNotEmpty ? '\n${m.note}' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (m.whatsappPhone.isNotEmpty)
                            IconButton(
                              tooltip: 'Chat WhatsApp',
                              icon: const Icon(
                                Icons.chat,
                                color: Color(0xFF128C7E),
                              ),
                              onPressed: () => BackupService.openWhatsAppChat(
                                phone: m.whatsappPhone,
                                message:
                                    'Halo Pak/Bu ${m.memberName}, koordinasi jadwal kelompok tani singkong.',
                              ),
                            ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                              size: 20,
                            ),
                            onPressed: () => appState.deleteGroupMember(m.id),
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

  Widget _row(String label, String val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _buildGroupShareText({
    required String groupName,
    required String ownerName,
    required double ownAreaHa,
    required List<GroupMember> members,
    required double totalAreaHa,
    required CalculationResult calc,
    required double totalEstTon,
  }) {
    final buf = StringBuffer();
    buf.writeln('*REKAP KELOMPOK TANI SINGKONG (UbiTrack)*');
    buf.writeln('Kelompok: $groupName');
    buf.writeln('Jumlah Petani: ${members.length + 1} orang');
    buf.writeln('Total Luas Lahan: ${totalAreaHa.toStringAsFixed(2)} ha');
    buf.writeln('Estimasi Panen Bersama: ±${totalEstTon.toStringAsFixed(1)} ton');
    buf.writeln('--------------------------------');
    buf.writeln('*KEBUTUHAN PUPUK GABUNGAN (Acuan PPL):*');
    buf.writeln('• Urea: ${calc.ureaKg.round()} kg');
    buf.writeln('• SP-36: ${calc.sp36Kg.round()} kg');
    buf.writeln('• KCl: ${calc.kclKg.round()} kg');
    buf.writeln('• Dolomit: ${calc.dolomiteMinKg.round()}–${calc.dolomiteMaxKg.round()} kg');
    buf.writeln('• Pupuk Kandang: ${calc.manureMinTon.toStringAsFixed(1)}–${calc.manureMaxTon.toStringAsFixed(1)} ton');
    buf.writeln('--------------------------------');
    buf.writeln('*Rincian Anggota:*');
    buf.writeln('- $ownerName: ${ownAreaHa.toStringAsFixed(2)} ha');
    for (final m in members) {
      buf.writeln('- ${m.memberName}: ${m.areaHa} ha (${m.variety})');
    }
    return buf.toString();
  }

  Future<void> _showMemberDialog(
    BuildContext context, {
    GroupMember? existing,
  }) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.memberName ?? '');
    final areaCtrl = TextEditingController(
      text: existing != null ? existing.areaHa.toString() : '0.5',
    );
    final varCtrl = TextEditingController(text: existing?.variety ?? 'Lokal');
    final estCtrl = TextEditingController(
      text: (existing != null && existing.estimatedHarvestTon > 0)
          ? existing.estimatedHarvestTon.toString()
          : '',
    );
    final waCtrl = TextEditingController(text: existing?.whatsappPhone ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    DateTime plantDate = existing?.plantingDate ?? DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              isEdit ? 'Edit Anggota Kelompok' : 'Tambah Anggota Kelompok',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Petani Anggota',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Luas (ha)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: estCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Est. Panen (ton)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: varCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Varietas yang Ditanam',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal Tanam'),
                    subtitle: Text(DateFormat('dd MMM yyyy').format(plantDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: plantDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => plantDate = picked);
                      }
                    },
                  ),
                  TextField(
                    controller: waCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final area =
                      double.tryParse(areaCtrl.text.replaceAll(',', '.')) ??
                          0.5;
                  final est =
                      double.tryParse(estCtrl.text.replaceAll(',', '.')) ?? 0;
                  await appState.saveGroupMember(
                    existingId: existing?.id,
                    memberName: nameCtrl.text,
                    areaHa: area <= 0 ? 0.1 : area,
                    variety: varCtrl.text,
                    plantingDate: plantDate,
                    estimatedHarvestTon: est,
                    whatsappPhone: waCtrl.text,
                    note: noteCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Simpan' : 'Tambah'),
              ),
            ],
          );
        },
      ),
    );
  }
}
