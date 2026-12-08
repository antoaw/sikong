import '../models/models.dart';

class GroupPerformanceStat {
  final String label;
  final int bedCount;
  final int totalPlants;
  final double totalHarvestKg;
  final double totalCostIdr;
  final double totalNetProfitIdr;

  const GroupPerformanceStat({
    required this.label,
    required this.bedCount,
    required this.totalPlants,
    required this.totalHarvestKg,
    required this.totalCostIdr,
    required this.totalNetProfitIdr,
  });

  double get avgKgPerPlant =>
      totalPlants > 0 ? totalHarvestKg / totalPlants : 0;

  double get avgCostPerPlant =>
      totalPlants > 0 ? totalCostIdr / totalPlants : 0;

  double get avgNetProfitPerPlant =>
      totalPlants > 0 ? totalNetProfitIdr / totalPlants : 0;

  double get avgCostPerKg =>
      totalHarvestKg > 0 ? totalCostIdr / totalHarvestKg : 0;
}

class BedComparisonReport {
  final List<PlantingBed> allBeds;
  final List<PlantingBed> harvestedBeds;
  final int totalPlants;
  final double totalTreatmentCost;
  final double totalHarvestKg;
  final double totalRevenueIdr;
  final double totalNetProfitIdr;

  final PlantingBed? highestYieldBed;
  final PlantingBed? highestProfitBed;
  final PlantingBed? mostCostEfficientBed;

  final List<GroupPerformanceStat> byVariety;
  final List<GroupPerformanceStat> byFertilizer;
  final String recommendation;

  const BedComparisonReport({
    required this.allBeds,
    required this.harvestedBeds,
    required this.totalPlants,
    required this.totalTreatmentCost,
    required this.totalHarvestKg,
    required this.totalRevenueIdr,
    required this.totalNetProfitIdr,
    required this.highestYieldBed,
    required this.highestProfitBed,
    required this.mostCostEfficientBed,
    required this.byVariety,
    required this.byFertilizer,
    required this.recommendation,
  });
}

class BedAnalysisService {
  BedAnalysisService._();

  static BedComparisonReport analyze(List<PlantingBed> beds) {
    final harvested = beds.where((b) => b.harvestKg > 0).toList();
    final totalPlants = beds.fold<int>(0, (s, b) => s + b.plantCount);
    final totalCost =
        beds.fold<double>(0, (s, b) => s + b.treatmentCostIdr);
    final totalHarvestKg =
        harvested.fold<double>(0, (s, b) => s + b.harvestKg);
    final totalRevenue =
        harvested.fold<double>(0, (s, b) => s + b.estimatedRevenueIdr);
    final totalProfit =
        harvested.fold<double>(0, (s, b) => s + b.netProfitIdr);

    PlantingBed? bestYield;
    PlantingBed? bestProfit;
    PlantingBed? bestEfficiency;

    if (harvested.isNotEmpty) {
      final sortedYield = List<PlantingBed>.from(harvested)
        ..sort((a, b) => b.kgPerPlant.compareTo(a.kgPerPlant));
      bestYield = sortedYield.first;

      final sortedProfit = List<PlantingBed>.from(harvested)
        ..sort((a, b) => b.netProfitPerPlant.compareTo(a.netProfitPerPlant));
      bestProfit = sortedProfit.first;

      final sortedEff = List<PlantingBed>.from(harvested)
        ..sort((a, b) => a.costPerKg.compareTo(b.costPerKg));
      bestEfficiency = sortedEff.first;
    }

    final byVariety = _aggregate(
      harvested,
      (b) => b.seedVariety.trim().isEmpty ? 'Tidak dicatat' : b.seedVariety.trim(),
    );
    final byFertilizer = _aggregate(
      harvested,
      (b) => b.fertilizerType.trim().isEmpty
          ? 'Tidak dicatat'
          : b.fertilizerType.trim(),
    );

    String recommendation;
    if (harvested.isEmpty) {
      recommendation =
          'Belum ada bedengan yang dicatat hasil panennya. Catat berat panen pada minimal 2 bedengan untuk melihat perbandingan bibit & pupuk terbaik.';
    } else if (bestProfit != null && bestYield != null) {
      if (bestProfit.id == bestYield.id) {
        recommendation =
            '${bestProfit.bedName} (${bestProfit.seedVariety} + ${bestProfit.fertilizerType}) '
            'unggul di bobot (${bestProfit.kgPerPlant.toStringAsFixed(2)} kg/pokok) sekaligus '
            'laba bersih tertinggi (Rp ${bestProfit.netProfitPerPlant.round()}/pokok). '
            'Perlakuan ini sangat layak diperluas pada tanam bulan berikutnya.';
      } else {
        recommendation =
            'Bobot tertinggi dicapai ${bestYield.bedName} (${bestYield.kgPerPlant.toStringAsFixed(2)} kg/pokok), '
            'tetapi paling menguntungkan secara biaya adalah ${bestProfit.bedName} '
            '(${bestProfit.seedVariety} + ${bestProfit.fertilizerType}, laba Rp ${bestProfit.netProfitPerPlant.round()}/pokok). '
            'Pertimbangkan perlakuan ${bestProfit.fertilizerType} untuk menghemat biaya dan mengoptimalkan laba.';
      }
    } else {
      recommendation = 'Catat hasil panen per bedengan untuk melihat analisis.';
    }

    return BedComparisonReport(
      allBeds: beds,
      harvestedBeds: harvested,
      totalPlants: totalPlants,
      totalTreatmentCost: totalCost,
      totalHarvestKg: totalHarvestKg,
      totalRevenueIdr: totalRevenue,
      totalNetProfitIdr: totalProfit,
      highestYieldBed: bestYield,
      highestProfitBed: bestProfit,
      mostCostEfficientBed: bestEfficiency,
      byVariety: byVariety,
      byFertilizer: byFertilizer,
      recommendation: recommendation,
    );
  }

  static List<GroupPerformanceStat> _aggregate(
    List<PlantingBed> beds,
    String Function(PlantingBed) keyFn,
  ) {
    final grouped = <String, List<PlantingBed>>{};
    for (final b in beds) {
      final key = keyFn(b);
      grouped.putIfAbsent(key, () => []).add(b);
    }

    final stats = grouped.entries.map((e) {
      final list = e.value;
      return GroupPerformanceStat(
        label: e.key,
        bedCount: list.length,
        totalPlants: list.fold<int>(0, (s, b) => s + b.effectivePlants),
        totalHarvestKg: list.fold<double>(0, (s, b) => s + b.harvestKg),
        totalCostIdr: list.fold<double>(0, (s, b) => s + b.treatmentCostIdr),
        totalNetProfitIdr: list.fold<double>(0, (s, b) => s + b.netProfitIdr),
      );
    }).toList();

    stats.sort((a, b) => b.avgNetProfitPerPlant.compareTo(a.avgNetProfitPerPlant));
    return stats;
  }
}
