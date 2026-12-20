import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/excel_template_service.dart';
import '../services/notification_service.dart';
import '../services/progress_analytics_service.dart';
import '../state/app_state.dart';
import '../widgets/active_plot_banner.dart';
import '../widgets/donut_chart_widget.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';

class ScheduleScreen extends StatefulWidget {
  final AppState appState;
  final bool embedded;

  const ScheduleScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  String _filter = 'semua'; // semua | pending | overdue | done

  AppState get appState => widget.appState;

  static const _validCategories = [
    'persiapan',
    'tanam',
    'pupuk',
    'rawat',
    'hama',
    'panen',
  ];

  @override
  Widget build(BuildContext context) {
    final cycle = appState.activeCycle;
    final plot = appState.plotForCycle(cycle);
    final tasks = cycle == null
        ? <ScheduleTask>[]
        : appState.tasksForCycle(cycle.id);
    final doneCount = tasks.where((t) => t.isDone).length;
    final progressSummary = ProgressAnalyticsService.computeTaskProgress(tasks);
    final donutSlices = <DonutSlice>[
      DonutSlice(
        id: 'done',
        label: 'Selesai',
        value: progressSummary.doneTasks.length.toDouble(),
        color: Colors.green.shade700,
        valueText: '${progressSummary.doneTasks.length}',
      ),
      DonutSlice(
        id: 'overdue',
        label: 'Terlambat',
        value: progressSummary.overdueTasks.length.toDouble(),
        color: Colors.red.shade700,
        valueText: '${progressSummary.overdueTasks.length}',
      ),
      DonutSlice(
        id: 'pending',
        label: 'Belum dikerjakan',
        value: progressSummary.pendingTasks.length.toDouble(),
        color: Colors.grey.shade500,
        valueText: '${progressSummary.pendingTasks.length}',
      ),
      if (progressSummary.cancelledTasks.isNotEmpty)
        DonutSlice(
          id: 'cancelled',
          label: 'Dibatalkan',
          value: progressSummary.cancelledTasks.length.toDouble(),
          color: Colors.amber.shade700,
          valueText: '${progressSummary.cancelledTasks.length}',
        ),
    ];

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Jadwal & Pengingat'),
              actions: [
                ExcelQuickActionButton(
                  appState: appState,
                  type: ImportDataType.jadwal,
                ),
                const HelpActionButton(screenKey: 'jadwal'),
                IconButton(
                  tooltip: appState.notificationsEnabled
                      ? 'Notifikasi H-1 & Hari H Aktif (ketuk untuk matikan)'
                      : 'Notifikasi Dimatikan (ketuk untuk aktifkan)',
                  icon: Icon(
                    appState.notificationsEnabled
                        ? Icons.notifications_active
                        : Icons.notifications_off_outlined,
                  ),
                  onPressed: () async {
                    final next = !appState.notificationsEnabled;
                    if (next) {
                      await NotificationService.instance.requestPermission();
                    }
                    await appState.setNotificationsEnabled(next);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          next
                              ? 'Pengingat notifikasi H-1 & Hari H diaktifkan (100% offline).'
                              : 'Semua pengingat notifikasi jadwal dinonaktifkan.',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
      floatingActionButton: cycle == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab_schedule',
              onPressed: () => _showTaskDialog(context, cycle: cycle),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Tambah Jadwal'),
            ),
      body: cycle == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada jadwal. Mulai dari menentukan tanggal tanam di Kebun > Petak.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
            )
          : Column(
              children: [
                ActivePlotSwitcherBar(appState: appState),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  color: Colors.green.shade50,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${plot?.name ?? 'Petak'} — ${cycle.name}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          if (widget.embedded)
                            IconButton(
                              tooltip: appState.notificationsEnabled
                                  ? 'Notifikasi H-1 & Hari H Aktif'
                                  : 'Notifikasi Dimatikan',
                              icon: Icon(
                                appState.notificationsEnabled
                                    ? Icons.notifications_active
                                    : Icons.notifications_off_outlined,
                                color: appState.notificationsEnabled
                                    ? Colors.green.shade800
                                    : Colors.grey,
                              ),
                              onPressed: () async {
                                final next = !appState.notificationsEnabled;
                                if (next) {
                                  await NotificationService.instance
                                      .requestPermission();
                                }
                                await appState.setNotificationsEnabled(next);
                              },
                            ),
                        ],
                      ),
                      Text(
                        'Selesai: $doneCount dari ${tasks.length} kegiatan • '
                        'Ketuk jadwal untuk edit, atau titik tiga untuk batalkan/hapus.',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      DonutChartWidget(
                        slices: donutSlices,
                        centerTitle: '${progressSummary.donePercent}%',
                        centerSubtitle:
                            '${progressSummary.doneTasks.length}/${progressSummary.totalCount}',
                        size: 98,
                        strokeWidth: 15,
                        compact: true,
                        emptyMessage:
                            'Belum ada jadwal. Mulai dari menentukan tanggal tanam.',
                        onSliceTap: (s) {
                          setState(() {
                            _filter = s.id == 'done'
                                ? 'done'
                                : (s.id == 'overdue' ? 'overdue' : 'pending');
                          });
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Semua'),
                          selected: _filter == 'semua',
                          onSelected: (_) => setState(() => _filter = 'semua'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Belum Selesai'),
                          selected: _filter == 'pending',
                          onSelected: (_) =>
                              setState(() => _filter = 'pending'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Terlambat'),
                          selected: _filter == 'overdue',
                          onSelected: (_) =>
                              setState(() => _filter = 'overdue'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Selesai'),
                          selected: _filter == 'done',
                          onSelected: (_) => setState(() => _filter = 'done'),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final visible = tasks.where((t) {
                        if (_filter == 'pending') {
                          return !t.isDone && !t.isCancelled;
                        }
                        if (_filter == 'done') return t.isDone;
                        if (_filter == 'overdue') {
                          return !t.isDone &&
                              !t.isCancelled &&
                              t.dueDate.isBefore(today);
                        }
                        return true;
                      }).toList();
                      if (visible.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Tidak ada jadwal untuk filter ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final task = visible[index];
                          return _buildTaskCard(context, cycle, task);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    PlantingCycle cycle,
    ScheduleTask task,
  ) {
    final dateFmt = DateFormat('dd MMM yyyy');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue = !task.isDone && task.dueDate.isBefore(today);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: task.isDone
          ? Colors.grey.shade100
          : (isOverdue ? Colors.orange.shade50 : null),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showTaskDialog(context, cycle: cycle, existing: task),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.isDone,
                onChanged: (_) => _handleToggleTaskDone(context, task),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _categoryChip(task.category),
                        Text(
                          'Rencana: ${dateFmt.format(task.dueDate)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color:
                                isOverdue ? Colors.red.shade700 : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    if (task.isDone && task.completedAt != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Realisasi selesai: ${dateFmt.format(task.completedAt!)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.green.shade800,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      task.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration:
                            task.isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (task.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      GlossaryText(
                        task.notes,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                    if (task.isCancelled) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Status: Dibatalkan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: task.notifyEnabled
                        ? 'Matikan pengingat'
                        : 'Aktifkan pengingat',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      task.notifyEnabled
                          ? Icons.notifications_active
                          : Icons.notifications_off_outlined,
                      size: 20,
                      color: task.notifyEnabled
                          ? Colors.green.shade700
                          : Colors.grey,
                    ),
                    onPressed: () => appState.toggleTaskNotification(task),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Edit atau Hapus Jadwal',
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (action) {
                      if (action == 'edit') {
                        _showTaskDialog(
                          context,
                          cycle: cycle,
                          existing: task,
                        );
                      } else if (action == 'cancel') {
                        appState.setTaskCancelled(
                          task,
                          !task.isCancelled,
                        );
                      } else if (action == 'delete') {
                        _confirmDeleteTask(context, task);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Edit Jadwal'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'cancel',
                        child: Row(
                          children: [
                            Icon(
                              task.isCancelled
                                  ? Icons.restore
                                  : Icons.cancel_outlined,
                              size: 18,
                              color: Colors.amber.shade900,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              task.isCancelled
                                  ? 'Aktifkan Kembali'
                                  : 'Tandai Dibatalkan',
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline,
                                size: 18, color: Colors.red),
                            SizedBox(width: 8),
                            Text(
                              'Hapus Jadwal',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(String category) {
    Color bg;
    switch (category) {
      case 'pupuk':
        bg = Colors.teal.shade100;
        break;
      case 'hama':
        bg = Colors.red.shade100;
        break;
      case 'panen':
        bg = Colors.amber.shade200;
        break;
      case 'tanam':
        bg = Colors.green.shade200;
        break;
      default:
        bg = Colors.blueGrey.shade100;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        category.toUpperCase(),
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Future<void> _handleToggleTaskDone(
    BuildContext context,
    ScheduleTask task,
  ) async {
    if (task.isDone) {
      await appState.toggleTaskDone(task);
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final plannedDay = DateTime(
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
    );
    if (today.isBefore(plannedDay)) {
      final dateStr = DateFormat('dd/MM/yyyy').format(task.dueDate);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Konfirmasi Selesai Lebih Awal'),
          content: Text(
            'Kegiatan ini dijadwalkan tanggal $dateStr. Tetap tandai selesai?',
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
    await appState.toggleTaskDone(task, completedAt: DateTime.now());
  }

  Future<void> _showTaskDialog(
    BuildContext context, {
    required PlantingCycle cycle,
    ScheduleTask? existing,
  }) async {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String category =
        (existing != null && _validCategories.contains(existing.category))
            ? existing.category
            : 'rawat';
    DateTime dueDate =
        existing?.dueDate ?? DateTime.now().add(const Duration(days: 3));
    String? titleErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isEdit ? 'Edit Jadwal Kebun' : 'Tambah Jadwal Kebun'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nama Kegiatan',
                      errorText: titleErr,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (titleErr != null) {
                        setDialogState(() => titleErr = null);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(category),
                    initialValue: category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'persiapan',
                        child: Text('Persiapan Lahan'),
                      ),
                      DropdownMenuItem(
                        value: 'tanam',
                        child: Text('Penanaman'),
                      ),
                      DropdownMenuItem(value: 'pupuk', child: Text('Pemupukan')),
                      DropdownMenuItem(value: 'rawat', child: Text('Perawatan')),
                      DropdownMenuItem(value: 'hama', child: Text('Cek Hama')),
                      DropdownMenuItem(value: 'panen', child: Text('Panen')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal Rencana Kegiatan'),
                    subtitle: Text(DateFormat('dd MMM yyyy').format(dueDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: dueDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setDialogState(() => dueDate = picked);
                      }
                    },
                  ),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (existing != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _confirmDeleteTask(context, existing);
                  },
                  child: const Text('Hapus'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) {
                    setDialogState(
                      () => titleErr = 'Nama kegiatan wajib diisi.',
                    );
                    return;
                  }
                  if (existing != null) {
                    await appState.updateTask(
                      existing: existing,
                      title: titleCtrl.text,
                      category: category,
                      dueDate: dueDate,
                      notes: notesCtrl.text,
                    );
                  } else {
                    await appState.addCustomTask(
                      cycleId: cycle.id,
                      title: titleCtrl.text,
                      category: category,
                      dueDate: dueDate,
                      notes: notesCtrl.text,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteTask(
    BuildContext context,
    ScheduleTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jadwal?'),
        content: Text(
          'Jadwal "${task.title}" akan dihapus dan notifikasi pengingatnya akan dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await appState.deleteTask(task);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jadwal berhasil dihapus.')),
        );
      }
    }
  }
}
