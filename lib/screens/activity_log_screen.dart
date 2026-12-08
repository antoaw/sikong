import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../state/app_state.dart';

class ActivityLogScreen extends StatefulWidget {
  final AppState appState;

  const ActivityLogScreen({super.key, required this.appState});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  String _selectedCategory = 'semua';
  String _selectedMonth = 'semua';
  final _searchCtrl = TextEditingController();

  static const _categories = <({String key, String label})>[
    (key: 'semua', label: 'Semua'),
    (key: 'bedengan', label: 'Bedengan'),
    (key: 'manual', label: 'Catatan Kebun'),
    (key: 'jadwal', label: 'Jadwal'),
    (key: 'keuangan', label: 'Keuangan'),
    (key: 'inventaris', label: 'Inventaris'),
    (key: 'bibit', label: 'Bibit'),
    (key: 'hama', label: 'Hama/AI'),
    (key: 'kebun', label: 'Petak/Periode'),
    (key: 'sistem', label: 'Sistem'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final allLogs = widget.appState.activityLogs;
        final monthFmt = DateFormat('yyyy-MM');
        final monthOptions = <String>{'semua'};
        for (final log in allLogs) {
          monthOptions.add(monthFmt.format(log.timestamp));
        }

        final query = _searchCtrl.text.trim().toLowerCase();
        final filtered = allLogs.where((log) {
          if (_selectedCategory != 'semua' &&
              log.category != _selectedCategory) {
            return false;
          }
          if (_selectedMonth != 'semua' &&
              monthFmt.format(log.timestamp) != _selectedMonth) {
            return false;
          }
          if (query.isNotEmpty) {
            final hay =
                '${log.title} ${log.detail} ${log.category}'.toLowerCase();
            if (!hay.contains(query)) return false;
          }
          return true;
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Riwayat Aktivitas & Jurnal'),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showManualNoteDialog(context),
            icon: const Icon(Icons.edit_note),
            label: const Text('Catat Aktivitas'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Cari aktivitas / bedengan...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          border: const OutlineInputBorder(),
                          suffixIcon: _searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_selectedMonth),
                        initialValue: monthOptions.contains(_selectedMonth)
                            ? _selectedMonth
                            : 'semua',
                        isDense: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        ),
                        items: monthOptions
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m == 'semua' ? 'Semua Bulan' : m,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedMonth = v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: _categories.map((cat) {
                    final selected = _selectedCategory == cat.key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          cat.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat.key),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Belum ada riwayat aktivitas untuk filter ini.\nSemua aktivitas di aplikasi otomatis tercatat di sini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final entry = filtered[index];
                          return _buildEntryCard(context, entry);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEntryCard(BuildContext context, ActivityLogEntry entry) {
    final dtFmt = DateFormat('dd MMM yyyy • HH:mm');
    final meta = _categoryMeta(entry.category);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: meta.color.withValues(alpha: 0.16),
          child: Icon(meta.icon, color: meta.color, size: 20),
        ),
        title: Text(
          entry.title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
        subtitle: Text(
          '${dtFmt.format(entry.timestamp)} • ${entry.category.toUpperCase()}'
          '${entry.detail.isNotEmpty ? '\n${entry.detail}' : ''}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: IconButton(
          tooltip: 'Hapus catatan ini',
          icon: const Icon(Icons.close, size: 17, color: Colors.grey),
          onPressed: () => widget.appState.deleteActivityLog(entry.id),
        ),
      ),
    );
  }

  ({IconData icon, Color color}) _categoryMeta(String category) {
    switch (category) {
      case 'bedengan':
        return (icon: Icons.view_agenda, color: Colors.green.shade800);
      case 'jadwal':
        return (icon: Icons.event_available, color: Colors.teal.shade700);
      case 'keuangan':
        return (icon: Icons.account_balance_wallet, color: Colors.orange.shade800);
      case 'inventaris':
        return (icon: Icons.inventory_2, color: Colors.indigo);
      case 'bibit':
        return (icon: Icons.grass, color: Colors.lightGreen.shade800);
      case 'hama':
        return (icon: Icons.bug_report, color: Colors.red.shade700);
      case 'kebun':
        return (icon: Icons.landscape, color: Colors.brown);
      case 'bisnis':
        return (icon: Icons.storefront, color: Colors.purple);
      case 'kelompok':
        return (icon: Icons.groups, color: Colors.blue.shade700);
      case 'manual':
        return (icon: Icons.edit_note, color: Colors.deepOrange);
      default:
        return (icon: Icons.history, color: Colors.blueGrey);
    }
  }

  Future<void> _showManualNoteDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final detailCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat Aktivitas Kebun Manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Judul Aktivitas (mis. Cek drainase Bedengan 1-3)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: detailCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Keterangan / Hasil Pengamatan',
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
              if (titleCtrl.text.trim().isEmpty) return;
              await widget.appState.logActivity(
                category: 'manual',
                action: 'catatan',
                title: titleCtrl.text,
                detail: detailCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan Catatan'),
          ),
        ],
      ),
    );
  }
}
