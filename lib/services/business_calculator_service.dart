class BusinessScenario {
  final String name;
  final double outputKg;
  final double grossRevenue;
  final double processingCost;
  final double netProfit;
  final double profitPerFreshKg;
  final String note;

  const BusinessScenario({
    required this.name,
    required this.outputKg,
    required this.grossRevenue,
    required this.processingCost,
    required this.netProfit,
    required this.profitPerFreshKg,
    required this.note,
  });
}

class BusinessComparisonResult {
  final double freshHarvestKg;
  final BusinessScenario rawSale;
  final BusinessScenario chipsSale;
  final BusinessScenario feedSilage;
  final BusinessScenario bestScenario;

  const BusinessComparisonResult({
    required this.freshHarvestKg,
    required this.rawSale,
    required this.chipsSale,
    required this.feedSilage,
    required this.bestScenario,
  });
}

class BusinessCalculatorService {
  BusinessCalculatorService._();

  /// Membandingkan margin keuntungan dari hasil panen singkong segar (kg)
  /// antara: (1) Jual Mentah, (2) Olah Keripik, (3) Olah Pakan/Silase Ternak.
  static BusinessComparisonResult compare({
    required double freshHarvestKg,
    required double rawPricePerKg,
    double rawHarvestCostPerKg = 150,
    double chipsYieldPercent = 32,
    double chipsPricePerKg = 28000,
    double chipsProcessCostPerFreshKg = 2800,
    double feedYieldPercent = 85,
    double feedValuePerKg = 2600,
    double feedProcessCostPerFreshKg = 450,
  }) {
    final safeKg = freshHarvestKg <= 0 ? 100.0 : freshHarvestKg;

    // 1. Jual Mentah (Tengkulak / Eceran)
    final rawGross = safeKg * rawPricePerKg;
    final rawCost = safeKg * rawHarvestCostPerKg;
    final rawNet = rawGross - rawCost;
    final rawScenario = BusinessScenario(
      name: 'Jual Mentah (Umbi Segar)',
      outputKg: safeKg,
      grossRevenue: rawGross,
      processingCost: rawCost,
      netProfit: rawNet,
      profitPerFreshKg: rawNet / safeKg,
      note: 'Cepat cair, risiko susut rendah, cocok untuk volume panen besar.',
    );

    // 2. Olahan Keripik Singkong
    final chipsKg = safeKg * (chipsYieldPercent / 100.0);
    final chipsGross = chipsKg * chipsPricePerKg;
    final chipsCost = safeKg * chipsProcessCostPerFreshKg;
    final chipsNet = chipsGross - chipsCost;
    final chipsScenario = BusinessScenario(
      name: 'Olahan Keripik Singkong',
      outputKg: chipsKg,
      grossRevenue: chipsGross,
      processingCost: chipsCost,
      netProfit: chipsNet,
      profitPerFreshKg: chipsNet / safeKg,
      note:
          'Nilai tambah tertinggi (rendemen ${chipsYieldPercent.toStringAsFixed(0)}%). Pilih varietas manis HCN rendah.',
    );

    // 3. Pakan Ternak / Silase Fermentasi
    final feedKg = safeKg * (feedYieldPercent / 100.0);
    final feedGross = feedKg * feedValuePerKg;
    final feedCost = safeKg * feedProcessCostPerFreshKg;
    final feedNet = feedGross - feedCost;
    final feedScenario = BusinessScenario(
      name: 'Pakan Ternak / Silase',
      outputKg: feedKg,
      grossRevenue: feedGross,
      processingCost: feedCost,
      netProfit: feedNet,
      profitPerFreshKg: feedNet / safeKg,
      note:
          'Wajib rajang-jemur atau fermentasi 14-21 hari agar kadar sianida (HCN) aman bagi ternak.',
    );

    final all = [rawScenario, chipsScenario, feedScenario];
    all.sort((a, b) => b.netProfit.compareTo(a.netProfit));

    return BusinessComparisonResult(
      freshHarvestKg: safeKg,
      rawSale: rawScenario,
      chipsSale: chipsScenario,
      feedSilage: feedScenario,
      bestScenario: all.first,
    );
  }
}
