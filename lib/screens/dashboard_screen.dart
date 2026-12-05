import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import 'guide_screen.dart';
import 'plots_screen.dart';

class DashboardScreen extends StatelessWidget {
  final AppState appState;
  final void Function(int tabIndex) onNavigateTab;

  const DashboardScreen({
    super.key,
    required this.appState,
    required this.onNavigateTab,
  });

  @override
  Widget build(BuildContext context) {
    final farmer = appState.farmer;
    final activeCycle = appState.activeCycle;
    final activePlot = appState.plotForCycle(activeCycle);
    final cycleTasks = activeCycle == null
        ? <ScheduleTask>[]
        : appState.tasksForCycle(activeCycle.id);
    final upcomingTasks =
        cycleTasks.where((t) => !t.isDone).take(3).toList();
    final cycleTx = activeCycle == null
        ? <FarmTransaction>[]
        : appState.transactionsForCycle(activeCycle.id);
    final summary = ReportService.summarize(cycleTx);
    final totalPhotos =
        appState.pestLogs.where((l) => l.photoPath != null).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SiKong • Budidaya Singkong'),
        actions: [
          IconButton(
            tooltip: 'Profil Petani & Backup',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => _showProfileAndBackupSheet(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: appState.refreshAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildFarmerHeader(context, farmer, totalPhotos),
            const SizedBox(height: 16),
            _buildCycleSelectorCard(context, activePlot, activeCycle),
            const SizedBox(height: 16),
            _buildQuickActions(context),
            const SizedBox(height: 16),
            if (activeCycle != null) ...[
              _buildFinanceSummaryCard(context, summary),
              const SizedBox(height: 16),
              _buildUpcomingTasksCard(context, upcomingTasks),
            ],
            const SizedBox(height: 16),
            _buildGuideBanner(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmerHeader(
    BuildContext context,
    FarmerProfile? farmer,
    int totalPhotos,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco, color: Colors.white, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Halo, ${farmer?.name ?? 'Petani'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Offline Ready',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${farmer?.farmerGroup.isNotEmpty == true ? farmer!.farmerGroup : 'Kelompok Tani'}'
            '${farmer?.village.isNotEmpty == true ? ' • ${farmer!.village}' : ''}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _statPill(Icons.landscape, '${appState.plots.length} Petak'),
              _statPill(Icons.autorenew, '${appState.cycles.length} Siklus'),
              _statPill(
                Icons.photo_camera,
                '$totalPhotos Foto AI',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCycleSelectorCard(
    BuildContext context,
    Plot? activePlot,
    PlantingCycle? activeCycle,
  ) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Petak & Siklus Aktif',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PlotsScreen(appState: appState),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_location_alt, size: 18),
                  label: const Text('Kelola Petak'),
                ),
              ],
            ),
            if (appState.cycles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada petak/siklus tanam. Tekan "Kelola Petak" untuk menambahkan.',
                ),
              )
            else ...[
              DropdownButtonFormField<String>(
                key: ValueKey(activeCycle?.id),
                initialValue: activeCycle?.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: appState.cycles.map((c) {
                  final plot = appState.plotForCycle(c);
                  return DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(
                      '${plot?.name ?? 'Petak'} (${plot?.areaHa ?? 0} ha) — ${c.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) appState.selectCycle(val);
                },
              ),
              if (activeCycle != null && activePlot != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        activeCycle.ageInDays < 0
                            ? 'H${activeCycle.ageInDays} menuju tanam'
                            : 'Umur ${activeCycle.ageInDays} hari',
                      ),
                    ),
                    Chip(
                      avatar: const Icon(Icons.straighten, size: 16),
                      label: Text(
                        '${activeCycle.spacingRowCm}x${activeCycle.spacingColCm} cm',
                      ),
                    ),
                    Chip(
                      avatar: const Icon(Icons.agriculture, size: 16),
                      label: Text(
                        'Panen: ${dateFmt.format(activeCycle.estimatedHarvestStart)}',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _quickBtn(
            context,
            icon: Icons.calculate,
            label: 'Kalkulator\nPupuk & Bibit',
            onTap: () => onNavigateTab(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickBtn(
            context,
            icon: Icons.bug_report,
            label: 'Diagnosa\n& Foto AI',
            onTap: () => onNavigateTab(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickBtn(
            context,
            icon: Icons.account_balance_wallet,
            label: 'Keuangan\n& Share WA',
            onTap: () => onNavigateTab(3),
          ),
        ),
      ],
    );
  }

  Widget _quickBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: scheme.primary, size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinanceSummaryCard(
    BuildContext context,
    ProfitLossSummary summary,
  ) {
    final profitColor =
        summary.netProfit >= 0 ? Colors.green.shade700 : Colors.red.shade700;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Ringkasan Untung-Rugi Siklus',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                TextButton(
                  onPressed: () => onNavigateTab(3),
                  child: const Text('Detail'),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _moneyTile(
                    'Modal/Biaya',
                    ReportService.formatRupiah(summary.totalExpense),
                    Colors.orange.shade800,
                  ),
                ),
                Expanded(
                  child: _moneyTile(
                    'Pemasukan',
                    ReportService.formatRupiah(summary.totalIncome),
                    Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Untung / Rugi Bersih',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  ReportService.formatRupiah(summary.netProfit),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: profitColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moneyTile(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingTasksCard(
    BuildContext context,
    List<ScheduleTask> upcomingTasks,
  ) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Jadwal Kebun Terdekat',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                TextButton(
                  onPressed: () => onNavigateTab(1),
                  child: const Text('Semua'),
                ),
              ],
            ),
            if (upcomingTasks.isEmpty)
              const Text('Semua jadwal di siklus ini sudah selesai! 🎉')
            else
              ...upcomingTasks.map(
                (t) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    icon: const Icon(Icons.radio_button_unchecked),
                    onPressed: () => appState.toggleTaskDone(t),
                  ),
                  title: Text(
                    t.title,
                    style: const TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(dateFmt.format(t.dueDate)),
                  trailing: Icon(
                    t.notifyEnabled
                        ? Icons.notifications_active
                        : Icons.notifications_off_outlined,
                    size: 18,
                    color: t.notifyEnabled ? Colors.green : Colors.grey,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideBanner(BuildContext context) {
    return Card(
      color: Colors.green.shade50,
      child: ListTile(
        leading: Icon(Icons.menu_book, color: Colors.green.shade800, size: 32),
        title: const Text(
          'Panduan Budidaya & Varietas (Offline)',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          'Tanah ultisol, syarat bibit stek, varietas keripik vs mentah, & pengurangan HCN untuk pakan ternak.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const GuideScreen()),
          );
        },
      ),
    );
  }

  Future<void> _showProfileAndBackupSheet(BuildContext context) async {
    final farmer = appState.farmer;
    final nameCtrl = TextEditingController(text: farmer?.name ?? '');
    final groupCtrl = TextEditingController(text: farmer?.farmerGroup ?? '');
    final villageCtrl = TextEditingController(text: farmer?.village ?? '');
    String tzValue = farmer?.timezone ?? 'Asia/Makassar';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Profil Petani & Backup Data',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Petani',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: groupCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Kelompok Tani',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: villageCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kampung / Kecamatan / Kabupaten',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: tzValue,
                      decoration: const InputDecoration(
                        labelText: 'Zona Waktu Pengingat',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Asia/Jakarta',
                          child: Text('WIB (Asia/Jakarta)'),
                        ),
                        DropdownMenuItem(
                          value: 'Asia/Makassar',
                          child: Text('WITA (Asia/Makassar — Kaltim/Kubar)'),
                        ),
                        DropdownMenuItem(
                          value: 'Asia/Jayapura',
                          child: Text('WIT (Asia/Jayapura)'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => tzValue = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () async {
                        await appState.updateFarmerProfile(
                          name: nameCtrl.text,
                          farmerGroup: groupCtrl.text,
                          village: villageCtrl.text,
                          timezone: tzValue,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Simpan Profil'),
                    ),
                    const Divider(height: 24),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final granted = await NotificationService.instance
                            .requestPermission();
                        if (!ctx.mounted) return;
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(
                              granted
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
                    OutlinedButton.icon(
                      onPressed: () async {
                        final json = await appState.exportBackupJson();
                        final dateTag =
                            DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
                        await BackupService.shareFileContent(
                          filename: 'sikong_backup_$dateTag.json',
                          content: json,
                          message:
                              'Backup data SiKong ($dateTag). Simpan file ini agar catatan kebun aman sebelum sinkronisasi cloud V2.',
                        );
                      },
                      icon: const Icon(Icons.backup_outlined),
                      label: const Text('Backup / Ekspor Semua Data (JSON)'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
