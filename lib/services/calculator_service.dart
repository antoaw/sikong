enum HarvestScenario { konservatif, normal, optimis }

class HarvestScenarioRange {
  final HarvestScenario scenario;
  final String label;
  final double minTonPerHa;
  final double maxTonPerHa;
  final double minTonForArea;
  final double maxTonForArea;

  const HarvestScenarioRange({
    required this.scenario,
    required this.label,
    required this.minTonPerHa,
    required this.maxTonPerHa,
    required this.minTonForArea,
    required this.maxTonForArea,
  });
}

class LaborHokEstimate {
  final double landPrepHok;
  final double plantingHok;
  final double weedingHok;
  final double harvestHok;

  const LaborHokEstimate({
    required this.landPrepHok,
    required this.plantingHok,
    required this.weedingHok,
    required this.harvestHok,
  });

  double get totalHok => landPrepHok + plantingHok + weedingHok + harvestHok;
}

class CalculationResult {
  final double areaHa;
  final double areaM2;
  final int spacingRowCm;
  final int spacingColCm;
  final double? soilPh;

  final int populationPerHa;
  final int baseCuttings;
  final int reserveMinCuttings;
  final int reserveMaxCuttings;

  final double ureaKg;
  final double sp36Kg;
  final double kclKg;
  final double dolomiteMinKg;
  final double dolomiteMaxKg;
  final String dolomiteNote;
  final double manureMinTon;
  final double manureMaxTon;

  final HarvestScenario selectedScenario;
  final List<HarvestScenarioRange> harvestScenarios;
  final double estimatedHarvestMinTon;
  final double estimatedHarvestMaxTon;

  final LaborHokEstimate laborHok;

  const CalculationResult({
    required this.areaHa,
    required this.areaM2,
    required this.spacingRowCm,
    required this.spacingColCm,
    required this.soilPh,
    required this.populationPerHa,
    required this.baseCuttings,
    required this.reserveMinCuttings,
    required this.reserveMaxCuttings,
    required this.ureaKg,
    required this.sp36Kg,
    required this.kclKg,
    required this.dolomiteMinKg,
    required this.dolomiteMaxKg,
    required this.dolomiteNote,
    required this.manureMinTon,
    required this.manureMaxTon,
    required this.selectedScenario,
    required this.harvestScenarios,
    required this.estimatedHarvestMinTon,
    required this.estimatedHarvestMaxTon,
    required this.laborHok,
  });

  int get totalMinCuttings => baseCuttings + reserveMinCuttings;
  int get totalMaxCuttings => baseCuttings + reserveMaxCuttings;
  double get ureaStage1Kg => ureaKg / 2;
  double get ureaStage2Kg => ureaKg / 2;
  double get kclStage1Kg => kclKg / 2;
  double get kclStage2Kg => kclKg / 2;
}

class CalculatorService {
  CalculatorService._();

  static CalculationResult calculate({
    required double areaHa,
    int spacingRowCm = 100,
    int spacingColCm = 80,
    double? soilPh,
    HarvestScenario scenario = HarvestScenario.konservatif,
    // Parameter dosis pupuk per ha yang dapat diubah
    double ureaKgPerHa = 200.0,
    double sp36KgPerHa = 100.0,
    double kclKgPerHa = 150.0,
    double? dolomiteMinKgPerHa,
    double? dolomiteMaxKgPerHa,
    double manureMinTonPerHa = 10.0,
    double manureMaxTonPerHa = 20.0,
    // Parameter kebutuhan tenaga kerja (HOK per ha) yang dapat diubah
    double hokLandPrepPerHa = 20.0,
    double hokPlantingPerHa = 12.0,
    double hokWeedingPerHa = 18.0,
    double hokHarvestPerHa = 25.0,
  }) {
    final safeAreaHa = areaHa <= 0 ? 0.01 : areaHa;
    final safeRow = spacingRowCm <= 10 ? 100 : spacingRowCm;
    final safeCol = spacingColCm <= 10 ? 80 : spacingColCm;

    final areaM2 = safeAreaHa * 10000.0;
    final cellAreaM2 = (safeRow / 100.0) * (safeCol / 100.0);
    final populationPerHa = (10000.0 / cellAreaM2).round();
    final baseCuttings = (areaM2 / cellAreaM2).round();
    final reserveMin = (baseCuttings * 0.05).ceil();
    final reserveMax = (baseCuttings * 0.10).ceil();

    final safeUrea = ureaKgPerHa < 0 ? 0.0 : ureaKgPerHa;
    final safeSp36 = sp36KgPerHa < 0 ? 0.0 : sp36KgPerHa;
    final safeKcl = kclKgPerHa < 0 ? 0.0 : kclKgPerHa;
    final safeManureMin = manureMinTonPerHa < 0 ? 0.0 : manureMinTonPerHa;
    final safeManureMax =
        manureMaxTonPerHa < safeManureMin ? safeManureMin : manureMaxTonPerHa;

    double dolMinPerHa;
    double dolMaxPerHa;
    String dolomiteNote;

    if (dolomiteMinKgPerHa != null && dolomiteMaxKgPerHa != null) {
      dolMinPerHa = dolomiteMinKgPerHa < 0 ? 0.0 : dolomiteMinKgPerHa;
      dolMaxPerHa =
          dolomiteMaxKgPerHa < dolMinPerHa ? dolMinPerHa : dolomiteMaxKgPerHa;
      dolomiteNote =
          'Menggunakan dosis dolomit kustom. Dosis sebaiknya disesuaikan hasil uji tanah dan saran PPL.';
    } else if (soilPh == null) {
      dolMinPerHa = 1000.0;
      dolMaxPerHa = 2000.0;
      dolomiteNote =
          'Asumsi tanah agak masam (pH 4,5-5,5). Dosis sebaiknya disesuaikan hasil uji tanah dan saran PPL.';
    } else if (soilPh < 4.5) {
      dolMinPerHa = 2000.0;
      dolMaxPerHa = 2500.0;
      dolomiteNote =
          'Tanah sangat masam (pH < 4,5). Tebar dolomit merata 2 minggu sebelum tanam.';
    } else if (soilPh <= 5.5) {
      dolMinPerHa = 1000.0;
      dolMaxPerHa = 2000.0;
      dolomiteNote =
          'Tanah masam (pH 4,5-5,5, khas ultisol). Tebar dolomit 1-2 minggu sebelum tanam.';
    } else if (soilPh <= 6.0) {
      dolMinPerHa = 500.0;
      dolMaxPerHa = 1000.0;
      dolomiteNote =
          'Tanah sedikit masam (pH 5,6-6,0). Dosis dolomit ringan cukup untuk menjaga pH.';
    } else {
      dolMinPerHa = 0.0;
      dolMaxPerHa = 300.0;
      dolomiteNote =
          'pH tanah sudah cukup baik (> 6,0). Dolomit bersifat opsional saja.';
    }

    final scenarios = <HarvestScenarioRange>[
      HarvestScenarioRange(
        scenario: HarvestScenario.konservatif,
        label: 'Konservatif (10-15 ton/ha)',
        minTonPerHa: 10.0,
        maxTonPerHa: 15.0,
        minTonForArea: 10.0 * safeAreaHa,
        maxTonForArea: 15.0 * safeAreaHa,
      ),
      HarvestScenarioRange(
        scenario: HarvestScenario.normal,
        label: 'Normal (15-20 ton/ha)',
        minTonPerHa: 15.0,
        maxTonPerHa: 20.0,
        minTonForArea: 15.0 * safeAreaHa,
        maxTonForArea: 20.0 * safeAreaHa,
      ),
      HarvestScenarioRange(
        scenario: HarvestScenario.optimis,
        label: 'Optimis (20-25 ton/ha)',
        minTonPerHa: 20.0,
        maxTonPerHa: 25.0,
        minTonForArea: 20.0 * safeAreaHa,
        maxTonForArea: 25.0 * safeAreaHa,
      ),
    ];

    final activeRange =
        scenarios.firstWhere((s) => s.scenario == scenario);

    final labor = LaborHokEstimate(
      landPrepHok: (hokLandPrepPerHa < 0 ? 0 : hokLandPrepPerHa) * safeAreaHa,
      plantingHok: (hokPlantingPerHa < 0 ? 0 : hokPlantingPerHa) * safeAreaHa,
      weedingHok: (hokWeedingPerHa < 0 ? 0 : hokWeedingPerHa) * safeAreaHa,
      harvestHok: (hokHarvestPerHa < 0 ? 0 : hokHarvestPerHa) * safeAreaHa,
    );

    return CalculationResult(
      areaHa: safeAreaHa,
      areaM2: areaM2,
      spacingRowCm: safeRow,
      spacingColCm: safeCol,
      soilPh: soilPh,
      populationPerHa: populationPerHa,
      baseCuttings: baseCuttings,
      reserveMinCuttings: reserveMin,
      reserveMaxCuttings: reserveMax,
      ureaKg: safeUrea * safeAreaHa,
      sp36Kg: safeSp36 * safeAreaHa,
      kclKg: safeKcl * safeAreaHa,
      dolomiteMinKg: dolMinPerHa * safeAreaHa,
      dolomiteMaxKg: dolMaxPerHa * safeAreaHa,
      dolomiteNote: dolomiteNote,
      manureMinTon: safeManureMin * safeAreaHa,
      manureMaxTon: safeManureMax * safeAreaHa,
      selectedScenario: scenario,
      harvestScenarios: scenarios,
      estimatedHarvestMinTon: activeRange.minTonForArea,
      estimatedHarvestMaxTon: activeRange.maxTonForArea,
      laborHok: labor,
    );
  }
}
