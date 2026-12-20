import 'package:flutter/material.dart';
import '../services/calculator_service.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/collapsible_guide_banner.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/glossary_text.dart';
import '../widgets/help_action_button.dart';

class CalculatorScreen extends StatefulWidget {
  final AppState appState;
  final bool embedded;

  const CalculatorScreen({
    super.key,
    required this.appState,
    this.embedded = false,
  });

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _areaCtrl = TextEditingController(text: '0.5');
  final _rowCtrl = TextEditingController(text: '100');
  final _colCtrl = TextEditingController(text: '80');
  final _phCtrl = TextEditingController(text: '5.0');

  // Parameter dosis pupuk per ha yang dapat diubah
  final _ureaPerHaCtrl = TextEditingController(text: '200');
  final _sp36PerHaCtrl = TextEditingController(text: '100');
  final _kclPerHaCtrl = TextEditingController(text: '150');
  final _manureMinCtrl = TextEditingController(text: '10');
  final _manureMaxCtrl = TextEditingController(text: '20');

  // Parameter kebutuhan HOK per ha yang dapat diubah
  final _hokLandCtrl = TextEditingController(text: '20');
  final _hokPlantCtrl = TextEditingController(text: '12');
  final _hokWeedCtrl = TextEditingController(text: '18');
  final _hokHarvestCtrl = TextEditingController(text: '25');

  HarvestScenario _scenario = HarvestScenario.konservatif;
  bool _syncedFromActive = false;

  @override
  void dispose() {
    _areaCtrl.dispose();
    _rowCtrl.dispose();
    _colCtrl.dispose();
    _phCtrl.dispose();
    _ureaPerHaCtrl.dispose();
    _sp36PerHaCtrl.dispose();
    _kclPerHaCtrl.dispose();
    _manureMinCtrl.dispose();
    _manureMaxCtrl.dispose();
    _hokLandCtrl.dispose();
    _hokPlantCtrl.dispose();
    _hokWeedCtrl.dispose();
    _hokHarvestCtrl.dispose();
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
      _phCtrl.text =
          plot.soilPh != null ? plot.soilPh!.toStringAsFixed(1) : '';
    });
  }

  double _parseDouble(TextEditingController c, double fallback) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0) return fallback;
    return v;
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

    final area = _parseDouble(_areaCtrl, 0.5);
    final rowCm = int.tryParse(_rowCtrl.text.trim()) ?? 100;
    final colCm = int.tryParse(_colCtrl.text.trim()) ?? 80;
    final ph = double.tryParse(_phCtrl.text.trim().replaceAll(',', '.'));

    final result = CalculatorService.calculate(
      areaHa: area <= 0 ? 0.5 : area,
      spacingRowCm: rowCm,
      spacingColCm: colCm,
      soilPh: ph,
      scenario: _scenario,
      ureaKgPerHa: _parseDouble(_ureaPerHaCtrl, 200),
      sp36KgPerHa: _parseDouble(_sp36PerHaCtrl, 100),
      kclKgPerHa: _parseDouble(_kclPerHaCtrl, 150),
      manureMinTonPerHa: _parseDouble(_manureMinCtrl, 10),
      manureMaxTonPerHa: _parseDouble(_manureMaxCtrl, 20),
      hokLandPrepPerHa: _parseDouble(_hokLandCtrl, 20),
      hokPlantingPerHa: _parseDouble(_hokPlantCtrl, 12),
      hokWeedingPerHa: _parseDouble(_hokWeedCtrl, 18),
      hokHarvestPerHa: _parseDouble(_hokHarvestCtrl, 25),
    );

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Kalkulator Bibit, Pupuk & HOK'),
              actions: [
                ExcelQuickActionButton(
                  appState: widget.appState,
                  type: ImportDataType.kalkulator,
                ),
                const HelpActionButton(screenKey: 'kalkulator'),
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
          const CollapsibleGuideBanner(
            title: 'Cara Pakai Kalkulator & Simulasi Banyak Skenario',
            steps: [
              'Tekan "Isi Otomatis dari Petak Aktif" atau ketik luas lahan, jarak tanam, dan pH tanah.',
              'Pilih skenario panen (Konservatif, Normal, Optimis) dan sesuaikan dosis pupuk serta HOK bila perlu.',
              'Ingin simulasi banyak skenario sekaligus tanpa mengetik ulang? Ketuk ikon Excel di pojok atas untuk unduh template & impor!',
            ],
          ),
          const SizedBox(height: 10),
          if (widget.embedded)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _loadFromActivePlot,
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('Isi Otomatis dari Petak Aktif'),
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: const GlossaryText(
              'Hitung kebutuhan stek, cadangan sulam, dolomit sesuai pH tanah, Urea, SP-36, KCl, serta tenaga kerja (HOK). Ketuk istilah bergaris bawah untuk melihat artinya.',
              style: TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Parameter Lahan & Jarak Tanam',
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
                            helperText: 'Mis. 0.5 = 5.000 m2',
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
                            labelText: 'pH Tanah',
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
                            labelText: 'Jarak Tanam (cm)',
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
          const SizedBox(height: 10),
          ExpansionTile(
            title: const Text(
              'Ubah Dosis Pupuk & Parameter HOK per Ha',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            subtitle: const Text(
              'Default: Urea 200, SP-36 100, KCl 150 kg/ha | HOK: 20/12/18/25',
              style: TextStyle(fontSize: 11.5),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dosis Pupuk per 1 Ha:',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _paramField(_ureaPerHaCtrl, 'Urea (kg/ha)')),
                        const SizedBox(width: 8),
                        Expanded(child: _paramField(_sp36PerHaCtrl, 'SP-36 (kg/ha)')),
                        const SizedBox(width: 8),
                        Expanded(child: _paramField(_kclPerHaCtrl, 'KCl (kg/ha)')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _paramField(_manureMinCtrl, 'Kandang Min (ton/ha)'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _paramField(_manureMaxCtrl, 'Kandang Max (ton/ha)'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tenaga Kerja (HOK per 1 Ha):',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _paramField(_hokLandCtrl, 'Olah Lahan')),
                        const SizedBox(width: 8),
                        Expanded(child: _paramField(_hokPlantCtrl, 'Tanam')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _paramField(_hokWeedCtrl, 'Penyiangan')),
                        const SizedBox(width: 8),
                        Expanded(child: _paramField(_hokHarvestCtrl, 'Panen')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildBibitCard(result),
          const SizedBox(height: 12),
          _buildFertilizerCard(result),
          const SizedBox(height: 12),
          _buildLaborHokCard(result),
          const SizedBox(height: 12),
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
                    'Dosis sebaiknya disesuaikan hasil uji tanah dan saran PPL. '
                    'Hasil sangat dipengaruhi varietas, tanah, hama, dan perawatan.',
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

  Widget _paramField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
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
            _row('Populasi per 1 Ha', '${r.populationPerHa} pokok/ha'),
            _row('Populasi Lahan Anda', '${r.baseCuttings} stek'),
            _row(
              'Cadangan Sulam (5-10%)',
              '${r.reserveMinCuttings} - ${r.reserveMaxCuttings} stek',
            ),
            _row(
              'Total Disiapkan',
              '${r.totalMinCuttings} - ${r.totalMaxCuttings} stek',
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
                Expanded(
                  child: Text(
                    'Kebutuhan Pupuk & Dolomit',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const Divider(),
            _row('Urea (Total)', '${r.ureaKg.toStringAsFixed(1)} kg',
                bold: true),
            _row(
              '  Susulan 1 (1 bln) & 2 (2-3 bln)',
              'masing-masing ${r.ureaStage1Kg.toStringAsFixed(1)} kg',
            ),
            _row(
              'SP-36 (Dasar / Tanam)',
              '${r.sp36Kg.toStringAsFixed(1)} kg',
              bold: true,
            ),
            _row('KCl (Total)', '${r.kclKg.toStringAsFixed(1)} kg', bold: true),
            _row(
              '  Susulan 1 (1 bln) & 2 (2-3 bln)',
              'masing-masing ${r.kclStage1Kg.toStringAsFixed(1)} kg',
            ),
            const Divider(),
            _row(
              'Dolomit (1-2 mgg pra-tanam)',
              '${r.dolomiteMinKg.round()} - ${r.dolomiteMaxKg.round()} kg',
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
              '${r.manureMinTon.toStringAsFixed(1)} - ${r.manureMaxTon.toStringAsFixed(1)} ton',
              bold: true,
            ),
            const SizedBox(height: 6),
            const Text(
              'Dosis sebaiknya disesuaikan hasil uji tanah dan saran PPL.',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLaborHokCard(CalculationResult r) {
    final h = r.laborHok;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.engineering_outlined, color: Colors.indigo),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Perkiraan Kebutuhan Tenaga Kerja (HOK)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const Divider(),
            _row('Olah Lahan & Guludan', '${h.landPrepHok.toStringAsFixed(1)} HOK'),
            _row('Penanaman Stek', '${h.plantingHok.toStringAsFixed(1)} HOK'),
            _row('Penyiangan & Perawatan', '${h.weedingHok.toStringAsFixed(1)} HOK'),
            _row('Panen & Angkut', '${h.harvestHok.toStringAsFixed(1)} HOK'),
            const Divider(),
            _row(
              'Total Perkiraan Tenaga',
              '${h.totalHok.toStringAsFixed(1)} HOK (Hari Orang Kerja)',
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
              'Perkiraan Hasil Panen (3 Skenario)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Konservatif (10-15 t/ha)'),
                  selected: _scenario == HarvestScenario.konservatif,
                  onSelected: (_) =>
                      setState(() => _scenario = HarvestScenario.konservatif),
                ),
                ChoiceChip(
                  label: const Text('Normal (15-20 t/ha)'),
                  selected: _scenario == HarvestScenario.normal,
                  onSelected: (_) =>
                      setState(() => _scenario = HarvestScenario.normal),
                ),
                ChoiceChip(
                  label: const Text('Optimis (20-25 t/ha)'),
                  selected: _scenario == HarvestScenario.optimis,
                  onSelected: (_) =>
                      setState(() => _scenario = HarvestScenario.optimis),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${r.estimatedHarvestMinTon.toStringAsFixed(1)} - '
              '${r.estimatedHarvestMaxTon.toStringAsFixed(1)} ton umbi segar',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Colors.green.shade900,
              ),
            ),
            const SizedBox(height: 4),
            ...r.harvestScenarios.map(
              (sc) => Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '- ${sc.label}: ${sc.minTonForArea.toStringAsFixed(1)} - ${sc.maxTonForArea.toStringAsFixed(1)} ton',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: sc.scenario == _scenario
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Hasil sangat dipengaruhi varietas, tanah, hama, dan perawatan.',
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
