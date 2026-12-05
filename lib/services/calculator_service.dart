class CalculationResult {
  final double areaHa;
  final double areaM2;
  final int spacingRowCm;
  final int spacingColCm;
  final double? soilPh;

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

  final double estimatedHarvestMinTon;
  final double estimatedHarvestMaxTon;

  const CalculationResult({
    required this.areaHa,
    required this.areaM2,
    required this.spacingRowCm,
    required this.spacingColCm,
    required this.soilPh,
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
    required this.estimatedHarvestMinTon,
    required this.estimatedHarvestMaxTon,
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
  }) {
    final safeAreaHa = areaHa <= 0 ? 0.01 : areaHa;
    final safeRow = spacingRowCm <= 10 ? 100 : spacingRowCm;
    final safeCol = spacingColCm <= 10 ? 80 : spacingColCm;

    final areaM2 = safeAreaHa * 10000.0;
    final cellAreaM2 = (safeRow / 100.0) * (safeCol / 100.0);
    final baseCuttings = (areaM2 / cellAreaM2).round();
    final reserveMin = (baseCuttings * 0.05).ceil();
    final reserveMax = (baseCuttings * 0.10).ceil();

    // Basis per 1 ha (acuan umum untuk lahan kering masam / ultisol)
    final ureaKg = 200.0 * safeAreaHa;
    final sp36Kg = 100.0 * safeAreaHa;
    final kclKg = 150.0 * safeAreaHa;
    final manureMinTon = 10.0 * safeAreaHa;
    final manureMaxTon = 20.0 * safeAreaHa;

    double dolMinPerHa;
    double dolMaxPerHa;
    String dolomiteNote;

    if (soilPh == null) {
      dolMinPerHa = 1000.0;
      dolMaxPerHa = 2000.0;
      dolomiteNote =
          'Asumsi tanah agak masam (pH 4,5–5,5). Lakukan uji pH agar dosis lebih tepat.';
    } else if (soilPh < 4.5) {
      dolMinPerHa = 2000.0;
      dolMaxPerHa = 2500.0;
      dolomiteNote =
          'Tanah sangat masam (pH < 4,5). Tebar dolomit merata 2 minggu sebelum tanam.';
    } else if (soilPh <= 5.5) {
      dolMinPerHa = 1000.0;
      dolMaxPerHa = 2000.0;
      dolomiteNote =
          'Tanah masam (pH 4,5–5,5, khas ultisol). Tebar dolomit 1–2 minggu sebelum tanam.';
    } else if (soilPh <= 6.0) {
      dolMinPerHa = 500.0;
      dolMaxPerHa = 1000.0;
      dolomiteNote =
          'Tanah sedikit masam (pH 5,6–6,0). Dosis dolomit ringan cukup untuk menjaga pH.';
    } else {
      dolMinPerHa = 0.0;
      dolMaxPerHa = 300.0;
      dolomiteNote =
          'pH tanah sudah cukup baik (> 6,0). Dolomit bersifat opsional saja.';
    }

    return CalculationResult(
      areaHa: safeAreaHa,
      areaM2: areaM2,
      spacingRowCm: safeRow,
      spacingColCm: safeCol,
      soilPh: soilPh,
      baseCuttings: baseCuttings,
      reserveMinCuttings: reserveMin,
      reserveMaxCuttings: reserveMax,
      ureaKg: ureaKg,
      sp36Kg: sp36Kg,
      kclKg: kclKg,
      dolomiteMinKg: dolMinPerHa * safeAreaHa,
      dolomiteMaxKg: dolMaxPerHa * safeAreaHa,
      dolomiteNote: dolomiteNote,
      manureMinTon: manureMinTon,
      manureMaxTon: manureMaxTon,
      estimatedHarvestMinTon: 15.0 * safeAreaHa,
      estimatedHarvestMaxTon: 25.0 * safeAreaHa,
    );
  }
}
