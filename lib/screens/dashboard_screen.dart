import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/progress_analytics_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../widgets/donut_chart_widget.dart';
import '../widgets/help_action_button.dart';
import 'activity_log_screen.dart';
import 'beds_screen.dart';
import 'business_screen.dart';
import 'calculator_screen.dart';
import 'group_dashboard_screen.dart';
import 'guide_screen.dart';
import 'pest_screen.dart';
import 'plots_screen.dart';
import 'scan_camera_screen.dart';

class DashboardScreen extends StatefulWidget {
  final AppState appState;
  final void Function(int tabIndex) onNavigateTab;
  final VoidCallback? onOpenScan;

  const DashboardScreen({
    super.key,
    required this.appState,
    required this.onNavigateTab,
    this.onOpenScan,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _scopeAllPlots = true;

  AppState get appState => widget.appState;
  void Function(int tabIndex) get onNavigateTab => widget.onNavigateTab;
  VoidCallback? get onOpenScan => widget.onOpenScan;

  @override
  Widget build(BuildContext context) {
    final farmer = appState.farmer;
    final activeCycle = appState.activeCycle;
    final activePlot = appState.plotForCycle(activeCycle);
    final cycleTasks = activeCycle == null
        ? <ScheduleTask>[]
        : appState.tasksForCycle(activeCycle.id);
    final cycleBeds = activeCycle == null
        ? <PlantingBed>[]
        : appState.bedsForCycle(activeCycle.id);
    final cyclePests = activeCycle == null
        ? <PestLog>[]
        : appState.pestLogsForCycle(activeCycle.id);
    final upcomingTasks = cycleTasks.where((t) => !t.isDone).take(3).toList();
    final cycleTx = activeCycle == null
        ? <FarmTransaction>[]
        : appState.transactionsForCycle(activeCycle.id);
    final scopedSummary = ReportService.summarize(
      (_scopeAllPlots || activeCycle == null)
          ? appState.transactions
          : cycleTx,
    );
    final activePestCount = activeCycle == null
        ? appState.pestLogs.length
        : cyclePests.length;
    final lifecycle = ProgressAnalyticsService.computeLifecycleProgress(
      plot: activePlot,
      cycle: activeCycle,
      cycleTasks: cycleTasks,
      cycleBeds: cycleBeds,
      cycleTransactions: cycleTx,
      cyclePestLogs: cyclePests,
      seedStocks: appState.seedStocks,
    );
    final multiPlotPerf = ProgressAnalyticsService.computeMultiPlotPerformance(
      plots: appState.plots,
      cycles: appState.cycles,
      transactions: appState.transactions,
      beds: appState.beds,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('UbiTrack v${AppConfig.appVersion} • Singkong'),
        actions: [
          IconButton(
            tooltip: 'Riwayat Aktivitas & Jurnal',
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ActivityLogScreen(appState: appState),
                ),
              );
            },
          ),
          const HelpActionButton(screenKey: 'beranda'),
          IconButton(
            tooltip: 'Menu Lainnya & Profil',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => onNavigateTab(4),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: appState.refreshAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildFarmerHeader(context, farmer),
            if (appState.shouldShowBackupReminder) ...[
              const SizedBox(height: 12),
              _buildBackupReminderBanner(context),
            ],
            const SizedBox(height: 12),
            _buildThreePrimaryActions(context),
            const SizedBox(height: 14),
            _buildCycleSelectorCard(context, activePlot, activeCycle),
            if (activeCycle != null) ...[
              const SizedBox(height: 14),
              _buildLifecycle7StageCard(
                context,
                plotName: activePlot?.name ?? 'Lahan Aktif',
                cycleName: activeCycle.name,
                lifecycle: lifecycle,
              ),
            ],
            if (activeCycle != null && cycleTx.isEmpty) ...[
              const SizedBox(height: 12),
              _buildEmptyFinancePromptCard(context),
            ],
            const SizedBox(height: 14),
            _buildTaskProgressDonutCard(context, cycleTasks),
            const SizedBox(height: 14),
            _buildOverviewSummaryCard(
              context,
              summary: scopedSummary,
              activePestCount: activePestCount,
              activePlotName: activePlot?.name,
            ),
            if (multiPlotPerf.length >= 2) ...[
              const SizedBox(height: 14),
              _buildMultiPlotComparisonCard(context, multiPlotPerf),
            ],
            const SizedBox(height: 14),
            _buildQuickActions(context),
            const SizedBox(height: 14),
            if (activeCycle != null) ...[
              _buildUpcomingTasksCard(context, upcomingTasks),
              const SizedBox(height: 14),
            ],
            _buildBackupStatusCard(context),
            const SizedBox(height: 14),
            _buildGuideBanner(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmerHeader(BuildContext context, FarmerProfile? farmer) {
    final scheme = Theme.of(context).colorScheme;
    final photoPath = farmer?.photoPath;
    final File? photoFile =
        (!kIsWeb && photoPath != null && File(photoPath).existsSync())
            ? File(photoPath)
            : null;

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
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.white,
                backgroundImage: photoFile != null
                    ? FileImage(photoFile)
                    : const AssetImage('assets/icon/sikong_icon.png')
                        as ImageProvider,
              ),
              const SizedBox(width: 10),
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
                  'v${AppConfig.appVersion} Offline',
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
            spacing: 10,
            runSpacing: 8,
            children: [
              _statPill(Icons.landscape, '${appState.plots.length} Petak'),
              _statPill(
                Icons.groups,
                '${appState.groupMembers.length + 1} Anggota',
              ),
              _statPill(
                Icons.inventory_2,
                '${appState.inventoryItems.length} Inventaris',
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
                    ActionChip(
                      avatar: const Icon(Icons.view_agenda, size: 16),
                      label: Text(
                        '${appState.bedsForCycle(activeCycle.id).length} Bedengan '
                        '(${appState.bedsForCycle(activeCycle.id).fold<int>(0, (s, b) => s + b.plantCount)} pkk)',
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BedsScreen(appState: appState),
                          ),
                        );
                      },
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
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.25,
      children: [
        _quickBtn(
          context,
          icon: Icons.view_agenda,
          label: 'Bedengan & Uji Pupuk',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => BedsScreen(appState: appState),
              ),
            );
          },
        ),
        _quickBtn(
          context,
          icon: Icons.history,
          label: 'Riwayat Aktivitas',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ActivityLogScreen(appState: appState),
              ),
            );
          },
        ),
        _quickBtn(
          context,
          icon: Icons.calculate,
          label: 'Kalkulator Pupuk',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => CalculatorScreen(appState: appState),
              ),
            );
          },
        ),
        _quickBtn(
          context,
          icon: Icons.storefront,
          label: 'Bisnis & Harga',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => BusinessScreen(appState: appState),
              ),
            );
          },
        ),
        _quickBtn(
          context,
          icon: Icons.groups,
          label: 'Kelompok Tani',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => GroupDashboardScreen(appState: appState),
              ),
            );
          },
        ),
        _quickBtn(
          context,
          icon: Icons.bug_report,
          label: 'Hama & Penyakit',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PestScreen(appState: appState),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBackupReminderBanner(BuildContext context) {
    final days = appState.daysSinceLastBackup;
    final msg = days < 0
        ? 'Data kebun belum pernah dicadangkan (${appState.unsavedSinceBackupCount} data). Cadangkan sekarang.'
        : 'Data belum dicadangkan $days hari. Cadangkan sekarang.';
    return Card(
      color: Colors.amber.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.orange.shade400),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.backup_outlined, color: Colors.orange.shade800),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              onPressed: () async {
                final res = await appState.createFullZipBackup();
                await BackupService.shareBinaryFile(
                  filename: res.filename,
                  bytes: res.bytes,
                  mimeType: 'application/zip',
                  message: 'Cadangan data & foto UbiTrack (${res.filename})',
                );
              },
              child: const Text('Cadangkan', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThreePrimaryActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            ),
            onPressed: () => onNavigateTab(2),
            icon: const Icon(Icons.remove_circle_outline, size: 18),
            label: const Text(
              'Catat Biaya',
              style: TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            ),
            onPressed: () => onNavigateTab(3),
            icon: const Icon(Icons.agriculture_outlined, size: 18),
            label: const Text(
              'Catat Panen',
              style: TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            ),
            onPressed: () {
              if (onOpenScan != null) {
                onOpenScan!();
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ScanCameraScreen(appState: appState),
                  ),
                );
              }
            },
            icon: const Icon(Icons.camera_alt_outlined, size: 18),
            label: const Text(
              'Foto Hama',
              style: TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTaskProgressDonutCard(
    BuildContext context,
    List<ScheduleTask> cycleTasks,
  ) {
    final summary = ProgressAnalyticsService.computeTaskProgress(cycleTasks);
    final slices = <DonutSlice>[
      DonutSlice(
        id: 'done',
        label: 'Selesai',
        value: summary.doneTasks.length.toDouble(),
        color: Colors.green.shade700,
        valueText: '${summary.doneTasks.length}',
      ),
      DonutSlice(
        id: 'overdue',
        label: 'Terlambat',
        value: summary.overdueTasks.length.toDouble(),
        color: Colors.red.shade700,
        valueText: '${summary.overdueTasks.length}',
      ),
      DonutSlice(
        id: 'pending',
        label: 'Belum dikerjakan',
        value: summary.pendingTasks.length.toDouble(),
        color: Colors.grey.shade500,
        valueText: '${summary.pendingTasks.length}',
      ),
      if (summary.cancelledTasks.isNotEmpty)
        DonutSlice(
          id: 'cancelled',
          label: 'Dibatalkan',
          value: summary.cancelledTasks.length.toDouble(),
          color: Colors.amber.shade700,
          valueText: '${summary.cancelledTasks.length}',
        ),
    ];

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
                  'Progres Kegiatan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                TextButton(
                  onPressed: () => onNavigateTab(1),
                  child: const Text('Buka Jadwal'),
                ),
              ],
            ),
            DonutChartWidget(
              slices: slices,
              centerTitle: '${summary.donePercent}%',
              centerSubtitle:
                  '${summary.doneTasks.length} dari ${summary.totalCount} kegiatan',
              emptyMessage:
                  'Belum ada jadwal. Mulai dari menentukan tanggal tanam.',
              onSliceTap: (slice) {
                final bucket = switch (slice.id) {
                  'done' => TaskStatusBucket.done,
                  'overdue' => TaskStatusBucket.overdue,
                  'cancelled' => TaskStatusBucket.cancelled,
                  _ => TaskStatusBucket.pending,
                };
                _showBucketTasksSheet(
                  context,
                  title: 'Kegiatan: ${slice.label}',
                  tasks: summary.tasksForBucket(bucket),
                );
              },
            ),
            if (summary.totalCount > 0) ...[
              const Divider(height: 20),
              const Text(
                'Progres per Tahap Budidaya',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              ...summary.phaseStats.map(
                (phase) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            phase.phaseName,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                          Text(
                            '${phase.doneCount}/${phase.totalCount} (${phase.percent}%)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: phase.ratio,
                          minHeight: 7,
                          backgroundColor: Colors.grey.shade200,
                          color: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showBucketTasksSheet(
    BuildContext context, {
    required String title,
    required List<ScheduleTask> tasks,
  }) {
    final dateFmt = DateFormat('dd/MM/yyyy');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(
              '$title (${tasks.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (tasks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Tidak ada kegiatan pada status ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Colors.black54),
                ),
              )
            else
              ...tasks.map(
                (t) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      t.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Rencana: ${dateFmt.format(t.dueDate)}'
                      '${t.completedAt != null ? ' • Selesai: ${dateFmt.format(t.completedAt!)}' : ''}',
                    ),
                    trailing: (!t.isDone && !t.isCancelled)
                        ? FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () async {
                              final now = DateTime.now();
                              final today = DateTime(now.year, now.month, now.day);
                              final due = DateTime(
                                t.dueDate.year,
                                t.dueDate.month,
                                t.dueDate.day,
                              );
                              if (today.isBefore(due)) {
                                final ok = await showDialog<bool>(
                                  context: ctx,
                                  builder: (dCtx) => AlertDialog(
                                    title: const Text('Konfirmasi Selesai Lebih Awal'),
                                    content: Text(
                                      'Kegiatan ini dijadwalkan tanggal ${dateFmt.format(t.dueDate)}. Tetap tandai selesai?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dCtx, false),
                                        child: const Text('Batal'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(dCtx, true),
                                        child: const Text('Ya, Tandai Selesai'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                              }
                              await appState.toggleTaskDone(t, completedAt: DateTime.now());
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: const Text('Selesai'),
                          )
                        : Icon(
                            t.isDone
                                ? Icons.check_circle
                                : Icons.cancel_outlined,
                            color: t.isDone
                                ? Colors.green.shade700
                                : Colors.amber.shade800,
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyFinancePromptCard(BuildContext context) {
    return Card(
      color: Colors.blue.shade50,
      child: ListTile(
        leading: Icon(Icons.receipt_long, color: Colors.blue.shade800),
        title: const Text(
          'Mulai catat biaya kebun Anda',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: const Text(
          'Belum ada transaksi pada siklus aktif ini. Catat biaya bibit, pupuk, atau tenaga kerja agar untung-rugi terhitung otomatis.',
          style: TextStyle(fontSize: 12),
        ),
        trailing: TextButton(
          onPressed: () => onNavigateTab(2),
          child: const Text('Catat'),
        ),
      ),
    );
  }

  Widget _buildOverviewSummaryCard(
    BuildContext context, {
    required ProfitLossSummary summary,
    required int activePestCount,
    String? activePlotName,
  }) {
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
                const Expanded(
                  child: Text(
                    'Ringkasan Kebun & Keuangan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                TextButton(
                  onPressed: () => onNavigateTab(2),
                  child: const Text('Detail'),
                ),
              ],
            ),
            if (appState.plots.length >= 2) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Semua Lahan'),
                    selected: _scopeAllPlots,
                    onSelected: (_) => setState(() => _scopeAllPlots = true),
                  ),
                  ChoiceChip(
                    label: Text(activePlotName ?? 'Lahan Aktif'),
                    selected: !_scopeAllPlots,
                    onSelected: (_) => setState(() => _scopeAllPlots = false),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: _moneyTile(
                    'Total Biaya',
                    ReportService.formatRupiah(summary.totalExpense),
                    Colors.orange.shade800,
                  ),
                ),
                Expanded(
                  child: _moneyTile(
                    'Total Pemasukan',
                    ReportService.formatRupiah(summary.totalIncome),
                    Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Laba / Rugi Bersih',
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
            const Divider(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  avatar: const Icon(Icons.scale_outlined, size: 15),
                  label: Text(
                    'Panen: ${summary.totalHarvestKg.toStringAsFixed(0)} kg',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                Chip(
                  avatar: const Icon(Icons.inventory_2_outlined, size: 15),
                  label: Text(
                    'Inventaris: ${ReportService.formatRupiah(appState.totalInventoryValue)}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                Chip(
                  avatar: const Icon(Icons.grass_outlined, size: 15),
                  label: Text(
                    'Bibit: ${ReportService.formatRupiah(appState.totalSeedValue)}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                Chip(
                  avatar: Icon(
                    Icons.bug_report_outlined,
                    size: 15,
                    color: activePestCount > 0 ? Colors.red.shade700 : null,
                  ),
                  label: Text(
                    'Hama aktif: $activePestCount',
                    style: const TextStyle(fontSize: 11.5),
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

  Widget _buildBackupStatusCard(BuildContext context) {
    final lastStr = appState.lastBackupAt.isEmpty
        ? 'Belum pernah dicadangkan'
        : DateFormat('dd MMM yyyy, HH:mm')
            .format(DateTime.parse(appState.lastBackupAt).toLocal());
    return Card(
      child: ListTile(
        leading: Icon(
          appState.shouldShowBackupReminder
              ? Icons.cloud_off_outlined
              : Icons.verified_user_outlined,
          color: appState.shouldShowBackupReminder
              ? Colors.orange.shade800
              : Colors.green.shade700,
        ),
        title: const Text(
          'Status Cadangan Data Lokal',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
        subtitle: Text(
          'Terakhir: $lastStr\nData belum dicadangkan: ${appState.unsavedSinceBackupCount} data',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: TextButton(
          onPressed: () => onNavigateTab(4),
          child: const Text('Atur'),
        ),
      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: scheme.primary, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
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
              const Text('Semua jadwal di siklus ini sudah selesai!')
            else
              ...upcomingTasks.map(
                (t) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    icon: const Icon(Icons.radio_button_unchecked),
                    onPressed: () async {
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final planned = DateTime(
                        t.dueDate.year,
                        t.dueDate.month,
                        t.dueDate.day,
                      );
                      if (today.isBefore(planned)) {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Konfirmasi Selesai Lebih Awal'),
                            content: Text(
                              'Kegiatan ini dijadwalkan tanggal ${DateFormat('dd/MM/yyyy').format(t.dueDate)}. Tetap tandai selesai?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Batal'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Ya, Tandai Selesai'),
                              ),
                            ],
                          ),
                        );
                        if (ok != true) return;
                      }
                      await appState.toggleTaskDone(
                        t,
                        completedAt: DateTime.now(),
                      );
                    },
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

  Widget _buildLifecycle7StageCard(
    BuildContext context, {
    required String plotName,
    required String cycleName,
    required LifecycleProgressSummary lifecycle,
  }) {
    void openStageTarget(String key) {
      switch (key) {
        case 'olah_lahan':
        case 'tanam':
        case 'pemupukan':
          onNavigateTab(1);
          break;
        case 'bedengan':
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => BedsScreen(appState: appState),
            ),
          );
          break;
        case 'perawatan':
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PestScreen(appState: appState),
            ),
          );
          break;
        case 'panen':
          onNavigateTab(3);
          break;
        case 'jual':
          onNavigateTab(2);
          break;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.timeline, color: Colors.green.shade800),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alur Progres Utuh (7 Tahap)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        '$plotName • $cycleName',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade800,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${lifecycle.totalPercent}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: lifecycle.totalPercent / 100.0,
                minHeight: 10,
                backgroundColor: Colors.grey.shade200,
                color: Colors.green.shade700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Posisi saat ini: ${lifecycle.currentStageTitle}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.green.shade900,
              ),
            ),
            const Divider(height: 18),
            ...lifecycle.stages.map((st) {
              final isDone = st.percent >= 100;
              final isStarted = st.percent > 0 && !isDone;
              final badgeColor = isDone
                  ? Colors.green.shade700
                  : (isStarted ? Colors.orange.shade800 : Colors.grey.shade500);
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => openStageTarget(st.key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: badgeColor,
                        child: isDone
                            ? const Icon(Icons.check,
                                size: 15, color: Colors.white)
                            : Text(
                                '${st.stepNumber}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    st.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${st.percent}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: badgeColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              st.detail,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: st.ratio,
                                minHeight: 5,
                                backgroundColor: Colors.grey.shade200,
                                color: badgeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right,
                          size: 18, color: Colors.grey),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiPlotComparisonCard(
    BuildContext context,
    List<PlotPerformanceSummary> perfList,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.compare_arrows, color: Colors.green.shade800),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Perbandingan Antar Lahan (Multi-Lahan)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...perfList.map((item) {
              final profitColor = item.netProfitIdr >= 0
                  ? Colors.green.shade800
                  : Colors.red.shade700;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.plot.name} (${item.plot.areaHa.toStringAsFixed(2)} ha)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Text(
                          ReportService.formatRupiah(item.netProfitIdr),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: profitColor,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.cycleCount} siklus • ${item.bedCount} bedengan • '
                      'Biaya ${ReportService.formatRupiah(item.totalExpenseIdr)} • '
                      'Panen ${item.totalHarvestKg.toStringAsFixed(0)} kg'
                      '${item.tonPerHa > 0 ? ' (${item.tonPerHa.toStringAsFixed(1)} t/ha)' : ''}',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ],
                ),
              );
            }),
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
}
