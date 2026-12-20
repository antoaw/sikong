import 'package:flutter/material.dart';
import '../state/app_state.dart';

/// Pemilih cepat Lahan / Siklus Aktif di bagian atas layar Kebun & Uang
/// agar pengguna multi-lahan bisa langsung pindah petak tanpa kembali ke Beranda.
class ActivePlotSwitcherBar extends StatelessWidget {
  final AppState appState;

  const ActivePlotSwitcherBar({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final cycles = appState.cycles;
    final active = appState.activeCycle;
    if (cycles.length <= 1 || active == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        border: Border(
          bottom: BorderSide(color: Colors.green.shade200),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.landscape_outlined, size: 18, color: Colors.green.shade800),
          const SizedBox(width: 8),
          const Text(
            'Lahan:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                isDense: true,
                value: active.id,
                items: cycles.map((c) {
                  final plot = appState.plotForCycle(c);
                  return DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(
                      '${plot?.name ?? 'Petak'} (${plot?.areaHa ?? 0} ha) — ${c.name}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (id) {
                  if (id != null) appState.selectCycle(id);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
