class BusinessScenario {
  final String name;
  final double outputKg;
  final double soldOutputKg;
  final double grossRevenue;
  final double processingCost;
  final double ownLaborValue;
  final double netProfitBeforeOwnLabor;
  final double netProfit;
  final double profitPerFreshKg;
  final double workHours;
  final double profitPerWorkHour;
  final String note;

  const BusinessScenario({
    required this.name,
    required this.outputKg,
    required this.soldOutputKg,
    required this.grossRevenue,
    required this.processingCost,
    required this.ownLaborValue,
    required this.netProfitBeforeOwnLabor,
    required this.netProfit,
    required this.profitPerFreshKg,
    required this.workHours,
    required this.profitPerWorkHour,
    required this.note,
  });
}

class BusinessComparisonResult {
  final double freshHarvestKg;
  final BusinessScenario rawSale;
  final BusinessScenario chipsSale;
  final BusinessScenario feedSilage;
  final BusinessScenario bestScenario;
  final bool showChipsRiskWarning;
  final String chipsRiskWarning;
  final String hcnSafetyWarning;

  const BusinessComparisonResult({
    required this.freshHarvestKg,
    required this.rawSale,
    required this.chipsSale,
    required this.feedSilage,
    required this.bestScenario,
    required this.showChipsRiskWarning,
    required this.chipsRiskWarning,
    required this.hcnSafetyWarning,
  });
}

/// Modul logika simulasi bisnis olahan singkong yang realistis.
class BusinessCalculatorService {
  BusinessCalculatorService._();

  static const double hoursPerWorkDay = 8.0;

  static const String defaultChipsRiskWarning =
      'Angka keripik belum tentu tercapai. Uji dulu skala kecil (misal 50 kg) sebelum produksi besar.';

  static const String defaultHcnWarning =
      'Peringatan Keamanan HCN: Singkong pahit tidak boleh diberikan mentah kepada ternak, wajib difermentasi atau dijemur sesuai petunjuk hingga aman.';

  /// Membandingkan margin keuntungan realistis dari panen singkong segar (kg)
  /// antara: (1) Jual Mentah, (2) Olah Keripik, (3) Pakan Ternak / Silase.
  static BusinessComparisonResult compare({
    required double freshHarvestKg,
    required double rawPricePerKg,
    double rawHarvestCostPerKg = 150,
    double chipsYieldPercent = 32,
    double chipsPricePerKg = 28000,
    // Rincian biaya olahan keripik (per kg umbi segar atau total)
    double chipsLaborCostPerFreshKg = 1200, // kupas, iris, goreng, jemur
    double chipsCookingOilCostPerFreshKg = 1500, // minyak goreng
    double chipsPackagingCostPerFreshKg = 700, // kemasan
    double chipsFuelCostPerFreshKg = 500, // gas / kayu bakar
    double chipsPermitCostTotal = 150000, // perizinan PIRT / operasional izin
    double? chipsProcessCostPerFreshKg, // opsional override untuk kompatibilitas
    // Faktor risiko pasar (% olahan tidak laku, bawaan 10%)
    double unsoldRiskPercent = 10.0,
    // Tenaga kerja sendiri (hari kerja & upah setara/hari)
    double ownWorkDaysRaw = 1.0,
    double ownWorkDaysChips = 8.0,
    double ownWorkDaysFeed = 2.5,
    double ownDailyWageIdr = 100000,
    // Parameter pakan ternak / silase
    double feedYieldPercent = 85,
    double feedValuePerKg = 2600,
    double feedProcessCostPerFreshKg = 450,
  }) {
    final safeKg = freshHarvestKg <= 0 ? 100.0 : freshHarvestKg;
    final safeUnsoldPct = unsoldRiskPercent.clamp(0.0, 90.0);
    final sellThroughRatio = (100.0 - safeUnsoldPct) / 100.0;
    final safeWage = ownDailyWageIdr < 0 ? 0.0 : ownDailyWageIdr;

    // 1. Jual Mentah (Umbi Segar)
    final rawGross = safeKg * (rawPricePerKg < 0 ? 0 : rawPricePerKg);
    final rawCost = safeKg * (rawHarvestCostPerKg < 0 ? 0 : rawHarvestCostPerKg);
    final rawBeforeOwn = rawGross - rawCost;
    final rawOwnLabor = (ownWorkDaysRaw < 0 ? 0 : ownWorkDaysRaw) * safeWage;
    final rawNet = rawBeforeOwn - rawOwnLabor;
    final rawHours = (ownWorkDaysRaw <= 0 ? 1.0 : ownWorkDaysRaw) * hoursPerWorkDay;
    final rawScenario = BusinessScenario(
      name: 'Jual Mentah (Umbi Segar)',
      outputKg: safeKg,
      soldOutputKg: safeKg,
      grossRevenue: rawGross,
      processingCost: rawCost,
      ownLaborValue: rawOwnLabor,
      netProfitBeforeOwnLabor: rawBeforeOwn,
      netProfit: rawNet,
      profitPerFreshKg: rawNet / safeKg,
      workHours: rawHours,
      profitPerWorkHour: rawNet / rawHours,
      note: 'Cepat cair, risiko pasar rendah, cocok untuk volume panen besar.',
    );

    // 2. Olahan Keripik Singkong (dengan komponen biaya realistis & risiko tak laku)
    final safeChipsYield = chipsYieldPercent.clamp(5.0, 80.0);
    final chipsKg = safeKg * (safeChipsYield / 100.0);
    final chipsSoldKg = chipsKg * sellThroughRatio;
    final chipsGross = chipsSoldKg * (chipsPricePerKg < 0 ? 0 : chipsPricePerKg);
    final perKgProcess = chipsProcessCostPerFreshKg ??
        ((chipsLaborCostPerFreshKg < 0 ? 0 : chipsLaborCostPerFreshKg) +
            (chipsCookingOilCostPerFreshKg < 0 ? 0 : chipsCookingOilCostPerFreshKg) +
            (chipsPackagingCostPerFreshKg < 0 ? 0 : chipsPackagingCostPerFreshKg) +
            (chipsFuelCostPerFreshKg < 0 ? 0 : chipsFuelCostPerFreshKg));
    final chipsCost = (safeKg * perKgProcess) +
        (chipsPermitCostTotal < 0 ? 0 : chipsPermitCostTotal);
    final chipsBeforeOwn = chipsGross - chipsCost;
    final chipsOwnLabor =
        (ownWorkDaysChips < 0 ? 0 : ownWorkDaysChips) * safeWage;
    final chipsNet = chipsBeforeOwn - chipsOwnLabor;
    final chipsHours =
        (ownWorkDaysChips <= 0 ? 1.0 : ownWorkDaysChips) * hoursPerWorkDay;
    final chipsScenario = BusinessScenario(
      name: 'Olahan Keripik Singkong',
      outputKg: chipsKg,
      soldOutputKg: chipsSoldKg,
      grossRevenue: chipsGross,
      processingCost: chipsCost,
      ownLaborValue: chipsOwnLabor,
      netProfitBeforeOwnLabor: chipsBeforeOwn,
      netProfit: chipsNet,
      profitPerFreshKg: chipsNet / safeKg,
      workHours: chipsHours,
      profitPerWorkHour: chipsNet / chipsHours,
      note:
          'Rendemen ${safeChipsYield.toStringAsFixed(0)}%, asumsi ${safeUnsoldPct.toStringAsFixed(0)}% tidak laku/susut. Pilih varietas manis HCN rendah.',
    );

    // 3. Pakan Ternak / Silase Fermentasi
    final safeFeedYield = feedYieldPercent.clamp(10.0, 100.0);
    final feedKg = safeKg * (safeFeedYield / 100.0);
    final feedSoldKg = feedKg * sellThroughRatio;
    final feedGross = feedSoldKg * (feedValuePerKg < 0 ? 0 : feedValuePerKg);
    final feedCost =
        safeKg * (feedProcessCostPerFreshKg < 0 ? 0 : feedProcessCostPerFreshKg);
    final feedBeforeOwn = feedGross - feedCost;
    final feedOwnLabor =
        (ownWorkDaysFeed < 0 ? 0 : ownWorkDaysFeed) * safeWage;
    final feedNet = feedBeforeOwn - feedOwnLabor;
    final feedHours =
        (ownWorkDaysFeed <= 0 ? 1.0 : ownWorkDaysFeed) * hoursPerWorkDay;
    final feedScenario = BusinessScenario(
      name: 'Pakan Ternak / Silase',
      outputKg: feedKg,
      soldOutputKg: feedSoldKg,
      grossRevenue: feedGross,
      processingCost: feedCost,
      ownLaborValue: feedOwnLabor,
      netProfitBeforeOwnLabor: feedBeforeOwn,
      netProfit: feedNet,
      profitPerFreshKg: feedNet / safeKg,
      workHours: feedHours,
      profitPerWorkHour: feedNet / feedHours,
      note: defaultHcnWarning,
    );

    final all = [rawScenario, chipsScenario, feedScenario];
    all.sort((a, b) => b.netProfit.compareTo(a.netProfit));

    final showChipsWarn = chipsScenario.netProfit > rawScenario.netProfit * 1.4 ||
        (chipsScenario.netProfit - rawScenario.netProfit) >= 1000000;

    return BusinessComparisonResult(
      freshHarvestKg: safeKg,
      rawSale: rawScenario,
      chipsSale: chipsScenario,
      feedSilage: feedScenario,
      bestScenario: all.first,
      showChipsRiskWarning: showChipsWarn,
      chipsRiskWarning: defaultChipsRiskWarning,
      hcnSafetyWarning: defaultHcnWarning,
    );
  }
}
