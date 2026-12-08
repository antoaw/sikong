import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/business_calculator_service.dart';
import '../services/report_service.dart';
import '../state/app_state.dart';
import '../utils/rupiah_input_formatter.dart';

class BusinessScreen extends StatefulWidget {
  final AppState appState;

  const BusinessScreen({super.key, required this.appState});

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  final _harvestCtrl = TextEditingController(text: '1000');
  final _rawPriceCtrl = TextEditingController(text: '1.800');
  final _chipsYieldCtrl = TextEditingController(text: '32');
  final _chipsPriceCtrl = TextEditingController(text: '28.000');
  final _chipsCostCtrl = TextEditingController(text: '2.800');
  final _feedValueCtrl = TextEditingController(text: '2.600');
  final _feedCostCtrl = TextEditingController(text: '450');

  static const _productTypes = [
    'Umbi Mentah',
    'Gaplek',
    'Keripik',
    'Pakan / Silase',
  ];

  @override
  void dispose() {
    _harvestCtrl.dispose();
    _rawPriceCtrl.dispose();
    _chipsYieldCtrl.dispose();
    _chipsPriceCtrl.dispose();
    _chipsCostCtrl.dispose();
    _feedValueCtrl.dispose();
    _feedCostCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Bisnis Olahan & Harga Pasar'),
              bottom: const TabBar(
                tabs: [
                  Tab(
                    icon: Icon(Icons.calculate_outlined),
                    text: 'Simulasi Olahan',
                  ),
                  Tab(
                    icon: Icon(Icons.storefront_outlined),
                    text: 'Harga Pembeli',
                  ),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildBusinessCalculatorTab(),
                _buildBuyerPricesTab(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBusinessCalculatorTab() {
    final harvestKg =
        double.tryParse(_harvestCtrl.text.replaceAll(',', '.')) ?? 1000;
    final rawPrice = RupiahInputFormatter.parse(_rawPriceCtrl.text);
    final chipsYield =
        double.tryParse(_chipsYieldCtrl.text.replaceAll(',', '.')) ?? 32;
    final chipsPrice = RupiahInputFormatter.parse(_chipsPriceCtrl.text);
    final chipsCost = RupiahInputFormatter.parse(_chipsCostCtrl.text);
    final feedVal = RupiahInputFormatter.parse(_feedValueCtrl.text);
    final feedCost = RupiahInputFormatter.parse(_feedCostCtrl.text);

    final result = BusinessCalculatorService.compare(
      freshHarvestKg: harvestKg,
      rawPricePerKg: rawPrice,
      chipsYieldPercent: chipsYield,
      chipsPricePerKg: chipsPrice,
      chipsProcessCostPerFreshKg: chipsCost,
      feedValuePerKg: feedVal,
      feedProcessCostPerFreshKg: feedCost,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REKOMENDASI PALING MENGUNTUNGKAN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  result.bestScenario.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Estimasi laba bersih: ${ReportService.formatRupiah(result.bestScenario.netProfit)} '
                  '(${ReportService.formatRupiah(result.bestScenario.profitPerFreshKg)}/kg umbi segar)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Parameter Simulasi',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _numField(_harvestCtrl, 'Volume Panen (kg)'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _rupiahField(_rawPriceCtrl, 'Harga Mentah (Rp/kg)'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _numField(_chipsYieldCtrl, 'Rendemen Keripik (%)'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _rupiahField(
                        _chipsPriceCtrl,
                        'Harga Keripik (Rp/kg)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _rupiahField(
                  _chipsCostCtrl,
                  'Biaya Olah Keripik (Rp / kg umbi segar)',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _rupiahField(_feedValueCtrl, 'Nilai Silase (Rp/kg)'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _rupiahField(
                        _feedCostCtrl,
                        'Biaya Fermentasi (Rp/kg)',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _scenarioCard(result.rawSale, Icons.local_shipping_outlined, Colors.blue),
        const SizedBox(height: 10),
        _scenarioCard(result.chipsSale, Icons.bakery_dining_outlined, Colors.orange),
        const SizedBox(height: 10),
        _scenarioCard(result.feedSilage, Icons.pets_outlined, Colors.teal),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _numField(TextEditingController ctrl, String label) {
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

  Widget _rupiahField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      inputFormatters: [RupiahInputFormatter()],
      decoration: InputDecoration(
        labelText: label,
        prefixText: 'Rp ',
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _scenarioCard(BusinessScenario s, IconData icon, Color accent) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            _sRow('Output Produk', '${s.outputKg.toStringAsFixed(0)} kg'),
            _sRow('Omzet Kotor', ReportService.formatRupiah(s.grossRevenue)),
            _sRow(
              'Biaya Proses / Panen',
              ReportService.formatRupiah(s.processingCost),
            ),
            _sRow(
              'Estimasi Laba Bersih',
              ReportService.formatRupiah(s.netProfit),
              bold: true,
              color: s.netProfit >= 0
                  ? Colors.green.shade800
                  : Colors.red.shade700,
            ),
            const SizedBox(height: 4),
            Text(
              s.note,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sRow(String k, String v, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: const TextStyle(fontSize: 13)),
          Text(
            v,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBuyerPricesTab(BuildContext context) {
    final prices = widget.appState.buyerPrices;
    final dateFmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_buyer_price',
        onPressed: () => _showBuyerDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Catat Harga'),
      ),
      body: prices.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada catatan harga pembeli/tengkulak.\nTekan "Catat Harga" untuk membandingkan harga terbaik di sekitar kebun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: prices.length,
              itemBuilder: (context, index) {
                final item = prices[index];
                final isTop = index == 0;
                return Card(
                  color: isTop ? Colors.green.shade50 : null,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => _showBuyerDialog(context, existing: item),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.buyerName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          '${ReportService.formatRupiah(item.pricePerKg)}/kg',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      '${item.productType} • ${dateFmt.format(item.recordedAt)}'
                      '${item.location.isNotEmpty ? ' • ${item.location}' : ''}'
                      '${item.note.isNotEmpty ? '\n${item.note}' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.whatsappPhone.isNotEmpty)
                          IconButton(
                            tooltip: 'Chat WhatsApp Pembeli',
                            icon: const Icon(
                              Icons.chat,
                              color: Color(0xFF128C7E),
                            ),
                            onPressed: () {
                              BackupService.openWhatsAppChat(
                                phone: item.whatsappPhone,
                                message:
                                    'Halo ${item.buyerName}, saya ingin menanyakan info pembelian ${item.productType} singkong.',
                              );
                            },
                          ),
                        IconButton(
                          tooltip: 'Hapus',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          onPressed: () =>
                              widget.appState.deleteBuyerPrice(item.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showBuyerDialog(
    BuildContext context, {
    BuyerPrice? existing,
  }) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.buyerName ?? '');
    final priceCtrl = TextEditingController(
      text: RupiahInputFormatter.formatInitial(existing?.pricePerKg),
    );
    final locCtrl = TextEditingController(text: existing?.location ?? '');
    final waCtrl = TextEditingController(text: existing?.whatsappPhone ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String productType =
        (existing != null && _productTypes.contains(existing.productType))
            ? existing.productType
            : _productTypes.first;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              isEdit ? 'Edit Harga Pembeli' : 'Catat Harga Pembeli / Tengkulak',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pembeli / Tengkulak / Pasar',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(productType),
                    initialValue: productType,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Produk',
                      border: OutlineInputBorder(),
                    ),
                    items: _productTypes
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => productType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Harga Beli (Rp / kg)',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Lokasi (mis. Pasar Bentian / Kutai Barat)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: waCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp (opsional, mis. 0812...)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (mis. jemput di kebun)',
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
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  final price = RupiahInputFormatter.parse(priceCtrl.text);

                  await widget.appState.saveBuyerPrice(
                    existingId: existing?.id,
                    buyerName: name,
                    productType: productType,
                    pricePerKg: price,
                    location: locCtrl.text,
                    whatsappPhone: waCtrl.text,
                    recordedAt: DateTime.now(),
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
