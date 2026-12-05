import 'package:flutter/material.dart';
import '../services/calculator_service.dart';
import '../state/app_state.dart';

class CalculatorScreen extends StatefulWidget {
  final AppState appState;

  const CalculatorScreen({super.key, required this.appState});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _areaCtrl = TextEditingController(text: '0.5');
  final _rowCtrl = TextEditingController(text: '100');
  final _colCtrl = TextEditingController(text: '80');
  final _phCtrl = TextEditingController(text: '5.0');
  bool _syncedFromActive = false;

  @override
  void dispose() {
    _areaCtrl.dispose();
    _rowCtrl.dispose();
    _colCtrl.dispose();
    _phCtrl.dispose();
    super.dispose();
  }

  void _loadFromActivePlot() {
    final cycle = widget.appState.activeCycle;
    final plot = widget.appState.plotForCycle(cycle);
    if (plot == null) return;
    setState(() {
      _areaCtrl.text = plot.areaHa.toString();
      _rowCtrl.text = (cycle?.spacingRowCm ?? 100).toString();
      _colCtrl.text = (cycle?.spacingColCm ?? 80).toString();
      _phCtrl.text = plot.soilPh != null ? plot.soilPh!.toStringAsFixed(1) : '';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_syncedFromActive && widget.appState.activeCycle != null) {
      _syncedFromActive = true;
      final cycle = widget.appState.activeCycle;
      final plot = widget.appState.plotForCycle(cycle);
      if (plot != null) {
        _areaCtrl.text = plot.areaHa.toString();
        _rowCtrl.text = (cycle?.spacingRowCm ?? 100).toString();
        _colCtrl.text = (cycle?.spacingColCm ?? 80).toString();
        _phCtrl.text =
            plot.soilPh != null ? plot.soilPh!.toStringAsFixed(1) : '';
      }
    }

    final area = double.tryParse(_areaCtrl.text.replaceAll(',', '.')) ?? 0.5;
    final rowCm = int.tryParse(_rowCtrl.text) ?? 100;
    final colCm = int.tryParse(_colCtrl.text) ?? 80;
    final ph = double.tryParse(_phCtrl.text.replaceAll(',', '.'));

    final result = CalculatorService.calculate(
      areaHa: area,
      spacingRowCm: rowCm,
      spacingColCm: colCm,
      soilPh: ph,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalkulator Bibit & Pupuk'),
        actions: [
          TextButton.icon(
            onPressed: _loadFromActivePlot,
            icon: const Icon(Icons.sync, size: 18),
            label: const Text('Isi dari Petak'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Parameter Kebun',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Luas (hektar)',
                            helperText: 'Mis. 0.5 = 5.000 m²',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _phCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'pH Tanah (opsional)',
                            helperText: 'Kosong = asumsi 5.0',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _rowCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Jarak Baris (cm)',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _colCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Jarak Dalam Baris (cm)',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _buildBibitCard(result),
          const SizedBox(height: 14),
          _buildFertilizerCard(result),
          const SizedBox(height: 14),
          _buildHarvestCard(result),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Colors.orange),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Angka di atas adalah acuan umum budidaya singkong di lahan kering masam. '
                    'Pastikan uji pH tanah dan konfirmasi dosis akhir bersama penyuluh (PPL) setempat.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildBibitCard(CalculationResult r) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.grass, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Kebutuhan Bibit Stek',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const Divider(),
            _row('Luas Lahan', '${r.areaM2.round()} m² (${r.areaHa} ha)'),
            _row('Populasi Utama', '${r.baseCuttings} stek'),
            _row(
              'Cadangan Sulam (5–10%)',
              '${r.reserveMinCuttings} – ${r.reserveMaxCuttings} stek',
            ),
            _row(
              'Total Disiapkan',
              '${r.totalMinCuttings} – ${r.totalMaxCuttings} stek',
              bold: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFertilizerCard(CalculationResult r) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.science, color: Colors.teal),
                SizedBox(width: 8),
                Text(
                  'Kebutuhan Pupuk & Dolomit',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const Divider(),
            _row('Urea (Total)', '${r.ureaKg.toStringAsFixed(1)} kg',
                bold: true),
            _row(
              '  • Susulan 1 (1 bln) & 2 (3 bln)',
              'masing-masing ${r.ureaStage1Kg.toStringAsFixed(1)} kg',
            ),
            _row(
              'SP-36 (Dasar / Tanam)',
              '${r.sp36Kg.toStringAsFixed(1)} kg',
              bold: true,
            ),
            _row('KCl (Total)', '${r.kclKg.toStringAsFixed(1)} kg', bold: true),
            _row(
              '  • Susulan 1 (1 bln) & 2 (3 bln)',
              'masing-masing ${r.kclStage1Kg.toStringAsFixed(1)} kg',
            ),
            const Divider(),
            _row(
              'Dolomit (1–2 mgg pra-tanam)',
              '${r.dolomiteMinKg.round()} – ${r.dolomiteMaxKg.round()} kg',
              bold: true,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                r.dolomiteNote,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
            _row(
              'Pupuk Kandang Matang',
              '${r.manureMinTon.toStringAsFixed(1)} – ${r.manureMaxTon.toStringAsFixed(1)} ton',
              bold: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHarvestCard(CalculationResult r) {
    return Card(
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Perkiraan Hasil Panen (Umur 8–10 Bulan)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Text(
              '${r.estimatedHarvestMinTon.toStringAsFixed(1)} – '
              '${r.estimatedHarvestMaxTon.toStringAsFixed(1)} ton umbi segar',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.green.shade800,
              ),
            ),
            const Text(
              'Basis acuan 15–25 ton/ha (tergantung varietas, kesuburan, dan perawatan).',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
