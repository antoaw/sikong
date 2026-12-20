import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../state/app_state.dart';
import '../widgets/help_action_button.dart';
import 'activity_log_screen.dart';
import 'glossary_screen.dart';
import 'group_dashboard_screen.dart';
import 'guide_screen.dart';
import 'help_center_screen.dart';
import 'profile_screen.dart';
import 'report_builder_screen.dart';
import 'template_import_screen.dart';

/// Menu Lainnya (Fase 9–14): akses mudah ke Laporan & Cetak, Cadangan, Sinkronisasi Cloud,
/// Profil Petani & Lahan, Pengaturan, Panduan Penggunaan, Glosarium, Template & Impor Data,
/// Kelompok Tani, dan Riwayat Aktivitas.
class LainnyaScreen extends StatelessWidget {
  final AppState appState;

  const LainnyaScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final farmer = appState.farmer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lainnya'),
        actions: const [
          HelpActionButton(screenKey: 'cadangan'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            color: Colors.green.shade50,
            child: ListTile(
              minVerticalPadding: 14,
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: Colors.green.shade700,
                child: const Icon(Icons.person, color: Colors.white, size: 28),
              ),
              title: Text(
                farmer?.name ?? 'Petani UbiTrack',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                '${farmer?.farmerGroup ?? ''} • ${farmer?.village ?? ''}\nUbiTrack v${AppConfig.appVersion} (100% Offline)',
                style: const TextStyle(fontSize: 13.5),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ProfileScreen(appState: appState),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          const _SectionHeader('Laporan, Data & Cadangan'),
          _MenuTile(
            icon: Icons.print_outlined,
            color: Colors.green.shade800,
            title: 'Laporan dan Cetak',
            subtitle: 'Pratinjau PDF, cetak printer, bagikan WhatsApp, & Excel',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ReportBuilderScreen(appState: appState),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.backup_outlined,
            color: Colors.blue.shade800,
            title: 'Cadangkan dan Pulihkan Data',
            subtitle: 'Simpan cadangan ZIP (+ foto) agar aman jika HP rusak',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfileScreen(
                  appState: appState,
                  initialFocusSection: 'backup',
                ),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.upload_file_outlined,
            color: Colors.teal.shade800,
            title: 'Template dan Impor Data',
            subtitle: 'Unduh template Excel (.xlsx) & impor data massal',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TemplateImportScreen(appState: appState),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.cloud_sync_outlined,
            color: Colors.indigo.shade700,
            title: 'Sinkronisasi Cloud',
            subtitle: 'Hubungkan Supabase (opsional, tetap bekerja offline)',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfileScreen(
                  appState: appState,
                  initialFocusSection: 'sync',
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),
          const _SectionHeader('Bantuan & Pengetahuan Petani'),
          _MenuTile(
            icon: Icons.help_center_outlined,
            color: Colors.green.shade700,
            title: 'Panduan Penggunaan',
            subtitle: 'Langkah pemakaian, FAQ, ulangi tur, & unduh panduan PDF',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const HelpCenterScreen(),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.menu_book_outlined,
            color: Colors.brown.shade700,
            title: 'Glosarium Istilah Pertanian',
            subtitle: 'Arti HST, stek, guludan, dolomit, HOK, rendemen, dll.',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const GlossaryScreen(),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.eco_outlined,
            color: Colors.lightGreen.shade800,
            title: 'Panduan Budidaya & Varietas',
            subtitle: 'Acuan pH tanah, jarak tanam, dan varietas singkong',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const GuideScreen(),
              ),
            ),
          ),

          const SizedBox(height: 14),
          const _SectionHeader('Kelompok, Profil & Pengaturan'),
          _MenuTile(
            icon: Icons.groups_outlined,
            color: Colors.orange.shade800,
            title: 'Kelompok Tani',
            subtitle: 'Koordinasi anggota dan jadwal panen kelompok',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => GroupDashboardScreen(appState: appState),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.history_outlined,
            color: Colors.blueGrey.shade700,
            title: 'Riwayat Aktivitas',
            subtitle: 'Catatan kronologis semua perubahan data di HP',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ActivityLogScreen(appState: appState),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.person_outline,
            color: Colors.green.shade800,
            title: 'Profil Petani dan Lahan',
            subtitle: 'Data diri, foto profil, luas tanah, & akun login',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfileScreen(appState: appState),
              ),
            ),
          ),
          _MenuTile(
            icon: Icons.settings_outlined,
            color: Colors.grey.shade800,
            title: 'Pengaturan',
            subtitle: 'Nomor PPL, notifikasi offline, & Hapus Data Uji',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfileScreen(
                  appState: appState,
                  initialFocusSection: 'settings',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.green.shade900,
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minVerticalPadding: 12,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 13.5),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
