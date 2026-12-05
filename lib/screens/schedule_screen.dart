import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';

class ScheduleScreen extends StatelessWidget {
  final AppState appState;

  const ScheduleScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final cycle = appState.activeCycle;
    final plot = appState.plotForCycle(cycle);
    final tasks = cycle == null
        ? <ScheduleTask>[]
        : appState.tasksForCycle(cycle.id);
    final doneCount = tasks.where((t) => t.isDone).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Jadwal & Pengingat'),
        actions: [
          IconButton(
            tooltip: 'Aktifkan Izin Notifikasi',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () async {
              final ok =
                  await NotificationService.instance.requestPermission();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Pengingat notifikasi aktif untuk jadwal kebun.'
                        : 'Izin notifikasi belum aktif. Cek pengaturan Android.',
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
              onPressed: () => _showAddTaskDialog(context, cycle),
              icon: const Icon(Icons.add_alarm),
              label: const Text('Tambah Jadwal'),
            ),
      body: cycle == null
          ? const Center(
              child: Text('Buat petak & siklus tanam dulu di Beranda.'),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: Colors.green.shade50,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${plot?.name ?? 'Petak'} — ${cycle.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Selesai: $doneCount dari ${tasks.length} kegiatan • '
                        'Notifikasi otomatis jam 07:00 di hari kegiatan.',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 90),
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return _buildTaskCard(context, task);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTaskCard(BuildContext context, ScheduleTask task) {
    final dateFmt = DateFormat('dd MMM yyyy');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue = !task.isDone && task.dueDate.isBefore(today);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: task.isDone
          ? Colors.grey.shade100
          : (isOverdue ? Colors.orange.shade50 : null),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: task.isDone,
              onChanged: (_) => appState.toggleTaskDone(task),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _categoryChip(task.category),
                      const SizedBox(width: 8),
                      Text(
                        dateFmt.format(task.dueDate),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isOverdue ? Colors.red.shade700 : Colors.grey,
                        ),
                      ),
                    ],
                  ),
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
                    Text(
                      task.notes,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: task.notifyEnabled
                  ? 'Matikan pengingat'
                  : 'Aktifkan pengingat',
              icon: Icon(
                task.notifyEnabled
                    ? Icons.notifications_active
                    : Icons.notifications_off_outlined,
                color: task.notifyEnabled ? Colors.green.shade700 : Colors.grey,
              ),
              onPressed: () => appState.toggleTaskNotification(task),
            ),
          ],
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

  Future<void> _showAddTaskDialog(
    BuildContext context,
    PlantingCycle cycle,
  ) async {
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String category = 'rawat';
    DateTime dueDate = DateTime.now().add(const Duration(days: 3));

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Tambah Jadwal Kebun'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Kegiatan',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'persiapan',
                        child: Text('Persiapan Lahan'),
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
                    title: const Text('Tanggal Kegiatan'),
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
                    maxLines: 2,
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
                  if (titleCtrl.text.trim().isEmpty) return;
                  await appState.addCustomTask(
                    cycleId: cycle.id,
                    title: titleCtrl.text,
                    category: category,
                    dueDate: dueDate,
                    notes: notesCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }
}
