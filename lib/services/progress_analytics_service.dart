import '../models/models.dart';

enum TaskStatusBucket { done, overdue, pending, cancelled }

class PhaseProgressStat {
  final String phaseName;
  final int doneCount;
  final int totalCount;

  const PhaseProgressStat({
    required this.phaseName,
    required this.doneCount,
    required this.totalCount,
  });

  double get ratio => totalCount > 0 ? doneCount / totalCount : 0.0;
  int get percent => (ratio * 100).round();
}

class TaskProgressSummary {
  final List<ScheduleTask> doneTasks;
  final List<ScheduleTask> overdueTasks;
  final List<ScheduleTask> pendingTasks;
  final List<ScheduleTask> cancelledTasks;
  final List<PhaseProgressStat> phaseStats;

  const TaskProgressSummary({
    required this.doneTasks,
    required this.overdueTasks,
    required this.pendingTasks,
    required this.cancelledTasks,
    required this.phaseStats,
  });

  int get totalCount =>
      doneTasks.length +
      overdueTasks.length +
      pendingTasks.length +
      cancelledTasks.length;

  int get donePercent =>
      totalCount > 0 ? ((doneTasks.length / totalCount) * 100).round() : 0;

  List<ScheduleTask> tasksForBucket(TaskStatusBucket bucket) {
    switch (bucket) {
      case TaskStatusBucket.done:
        return doneTasks;
      case TaskStatusBucket.overdue:
        return overdueTasks;
      case TaskStatusBucket.pending:
        return pendingTasks;
      case TaskStatusBucket.cancelled:
        return cancelledTasks;
    }
  }
}

class ExpenseDonutSliceData {
  final String label;
  final double amountIdr;
  final double ratio;
  final int percent;

  const ExpenseDonutSliceData({
    required this.label,
    required this.amountIdr,
    required this.ratio,
    required this.percent,
  });
}

class DatasetClassProgress {
  final String labelKey;
  final String displayName;
  final int photoCount;
  final int targetCount;

  const DatasetClassProgress({
    required this.labelKey,
    required this.displayName,
    required this.photoCount,
    required this.targetCount,
  });

  double get ratio =>
      targetCount > 0 ? (photoCount / targetCount).clamp(0.0, 1.0) : 0.0;
  int get percent => (ratio * 100).round();
}

/// Modul perhitungan murni untuk seluruh Diagram Lingkaran (Donut Chart) & Progres Fase 10.
class ProgressAnalyticsService {
  ProgressAnalyticsService._();

  static TaskProgressSummary computeTaskProgress(
    List<ScheduleTask> tasks, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);

    final done = <ScheduleTask>[];
    final overdue = <ScheduleTask>[];
    final pending = <ScheduleTask>[];
    final cancelled = <ScheduleTask>[];

    for (final t in tasks) {
      if (t.isCancelled) {
        cancelled.add(t);
      } else if (t.isDone) {
        done.add(t);
      } else {
        final due = DateTime(t.dueDate.year, t.dueDate.month, t.dueDate.day);
        if (due.isBefore(today)) {
          overdue.add(t);
        } else {
          pending.add(t);
        }
      }
    }

    // Kelompokkan progres per fase budidaya utama
    final phaseGroups = <String, List<ScheduleTask>>{
      'Olah Lahan': [],
      'Tanam': [],
      'Pemupukan': [],
      'Penyiangan': [],
      'Panen': [],
    };

    for (final t in tasks) {
      if (t.isCancelled) continue;
      final phase = _mapTaskToPhase(t);
      if (phase != null) {
        phaseGroups[phase]!.add(t);
      }
    }

    final phaseStats = phaseGroups.entries.map((e) {
      final doneInPhase = e.value.where((t) => t.isDone).length;
      return PhaseProgressStat(
        phaseName: e.key,
        doneCount: doneInPhase,
        totalCount: e.value.length,
      );
    }).toList();

    return TaskProgressSummary(
      doneTasks: done,
      overdueTasks: overdue,
      pendingTasks: pending,
      cancelledTasks: cancelled,
      phaseStats: phaseStats,
    );
  }

  static String? _mapTaskToPhase(ScheduleTask t) {
    final titleLower = t.title.toLowerCase();
    if (t.category == 'persiapan' || titleLower.contains('olah lahan')) {
      return 'Olah Lahan';
    }
    if (t.category == 'tanam' || titleLower.contains('tanam')) {
      return 'Tanam';
    }
    if (t.category == 'pupuk' || titleLower.contains('pupuk')) {
      return 'Pemupukan';
    }
    if (t.category == 'rawat' ||
        titleLower.contains('siang') ||
        titleLower.contains('gulma')) {
      return 'Penyiangan';
    }
    if (t.category == 'panen' || titleLower.contains('panen')) {
      return 'Panen';
    }
    return null;
  }

  static List<ExpenseDonutSliceData> computeExpenseByCategory(
    List<FarmTransaction> transactions,
  ) {
    final grouped = <String, double>{
      'Bibit': 0,
      'Pupuk': 0,
      'Tenaga Kerja': 0,
      'Transportasi': 0,
      'Lainnya': 0,
    };

    for (final tx in transactions) {
      if (tx.isIncome) continue;
      final cat = tx.category.toLowerCase();
      if (cat.contains('bibit') || cat.contains('stek')) {
        grouped['Bibit'] = (grouped['Bibit'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('pupuk') || cat.contains('dolomit')) {
        grouped['Pupuk'] = (grouped['Pupuk'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('tenaga') || cat.contains('olah')) {
        grouped['Tenaga Kerja'] = (grouped['Tenaga Kerja'] ?? 0) + tx.amountIdr;
      } else if (cat.contains('transport') || cat.contains('panen')) {
        grouped['Transportasi'] = (grouped['Transportasi'] ?? 0) + tx.amountIdr;
      } else {
        grouped['Lainnya'] = (grouped['Lainnya'] ?? 0) + tx.amountIdr;
      }
    }

    final total = grouped.values.fold<double>(0, (s, v) => s + v);
    if (total <= 0) return const [];

    return grouped.entries.where((e) => e.value > 0).map((e) {
      final ratio = e.value / total;
      return ExpenseDonutSliceData(
        label: e.key,
        amountIdr: e.value,
        ratio: ratio,
        percent: (ratio * 100).round(),
      );
    }).toList();
  }

  /// Menghitung Tracker 7 Tahap Progres Budidaya Utuh (0% - 100%) per Lahan/Siklus:
  /// 1) Olah Lahan & Guludan (15%)
  /// 2) Bibit & Pembuatan Bedengan (15%)
  /// 3) Penanaman & Penyulaman (15%)
  /// 4) Pemupukan Dasar & Susulan (15%)
  /// 5) Perawatan, Penyiangan & Cek Hama (15%)
  /// 6) Panen / Hasil kg (15%)
  /// 7) Penjualan & Tutup Buku (10%)
  static LifecycleProgressSummary computeLifecycleProgress({
    required Plot? plot,
    required PlantingCycle? cycle,
    required List<ScheduleTask> cycleTasks,
    required List<PlantingBed> cycleBeds,
    required List<FarmTransaction> cycleTransactions,
    required List<PestLog> cyclePestLogs,
    required List<SeedStock> seedStocks,
  }) {
    final activeTasks = cycleTasks.where((t) => !t.isCancelled).toList();

    double taskRatio(bool Function(ScheduleTask) matcher) {
      final list = activeTasks.where(matcher).toList();
      if (list.isEmpty) return 0.0;
      return list.where((t) => t.isDone).length / list.length;
    }

    // 1. Olah Lahan & Guludan (15%)
    final prepTasks = activeTasks
        .where((t) =>
            t.category == 'persiapan' ||
            t.title.toLowerCase().contains('olah lahan') ||
            t.title.toLowerCase().contains('dolomit'))
        .toList();
    double s1Ratio;
    String s1Detail;
    if (prepTasks.isNotEmpty) {
      final done = prepTasks.where((t) => t.isDone).length;
      s1Ratio = done / prepTasks.length;
      s1Detail = '$done dari ${prepTasks.length} kegiatan olah lahan selesai';
    } else {
      s1Ratio = plot != null ? 0.5 : 0.0;
      s1Detail = plot != null
          ? 'Petak ${plot.name} tercatat (${plot.areaHa} ha)'
          : 'Belum ada petak lahan';
    }

    // 2. Bibit & Pembuatan Bedengan (15%)
    final hasSeeds = seedStocks.isNotEmpty;
    final hasBeds = cycleBeds.isNotEmpty;
    final totalPlants = cycleBeds.fold<int>(0, (s, b) => s + b.plantCount);
    double s2Ratio = 0.0;
    if (hasBeds && hasSeeds) {
      s2Ratio = 1.0;
    } else if (hasBeds) {
      s2Ratio = 0.8;
    } else if (hasSeeds) {
      s2Ratio = 0.4;
    }
    final s2Detail = hasBeds
        ? '${cycleBeds.length} bedengan ($totalPlants pokok)${hasSeeds ? ' + stok bibit siap' : ''}'
        : (hasSeeds
            ? '${seedStocks.length} stok bibit tercatat, belum ada bedengan'
            : 'Belum ada bedengan maupun stok bibit');

    // 3. Penanaman & Penyulaman (15%)
    final plantTasks = activeTasks
        .where((t) =>
            t.category == 'tanam' ||
            t.title.toLowerCase().contains('tanam') ||
            t.title.toLowerCase().contains('sulam'))
        .toList();
    double s3Ratio;
    String s3Detail;
    if (plantTasks.isNotEmpty) {
      final done = plantTasks.where((t) => t.isDone).length;
      s3Ratio = done / plantTasks.length;
      s3Detail = '$done dari ${plantTasks.length} kegiatan tanam/sulam selesai';
    } else {
      s3Ratio = hasBeds ? 0.5 : 0.0;
      s3Detail = hasBeds ? 'Bedengan sudah ditanam' : 'Belum mulai penanaman';
    }

    // 4. Pemupukan Dasar & Susulan (15%)
    final fertTasks = activeTasks
        .where((t) =>
            t.category == 'pupuk' || t.title.toLowerCase().contains('pupuk'))
        .toList();
    final hasFertExpense = cycleTransactions.any(
      (tx) => !tx.isIncome && tx.category.toLowerCase().contains('pupuk'),
    );
    double s4Ratio = taskRatio(
      (t) => t.category == 'pupuk' || t.title.toLowerCase().contains('pupuk'),
    );
    if (fertTasks.isEmpty && hasFertExpense) s4Ratio = 0.5;
    final s4Detail = fertTasks.isNotEmpty
        ? '${fertTasks.where((t) => t.isDone).length} dari ${fertTasks.length} jadwal pemupukan selesai'
        : (hasFertExpense
            ? 'Biaya pupuk sudah tercatat'
            : 'Belum ada jadwal/catatan pemupukan');

    // 5. Perawatan, Penyiangan & Cek Hama (15%)
    final careTasks = activeTasks
        .where((t) =>
            t.category == 'rawat' ||
            t.category == 'hama' ||
            t.title.toLowerCase().contains('siang') ||
            t.title.toLowerCase().contains('babi'))
        .toList();
    double s5Ratio;
    String s5Detail;
    if (careTasks.isNotEmpty) {
      final done = careTasks.where((t) => t.isDone).length;
      s5Ratio = done / careTasks.length;
      if (cyclePestLogs.isNotEmpty && s5Ratio < 1.0) {
        s5Ratio = (s5Ratio + 0.15).clamp(0.0, 1.0);
      }
      s5Detail =
          '$done/${careTasks.length} perawatan selesai • ${cyclePestLogs.length} cek hama';
    } else {
      s5Ratio = cyclePestLogs.isNotEmpty ? 0.5 : 0.0;
      s5Detail = cyclePestLogs.isNotEmpty
          ? '${cyclePestLogs.length} pengamatan hama tercatat'
          : 'Belum ada catatan perawatan/hama';
    }

    // 6. Panen / Hasil kg (15%)
    final harvestTxKg = cycleTransactions
        .where((t) => t.isIncome)
        .fold<double>(0, (s, t) => s + t.weightKg);
    final harvestBedKg = cycleBeds.fold<double>(0, (s, b) => s + b.harvestKg);
    final totalHarvestKg = harvestTxKg > 0 ? harvestTxKg : harvestBedKg;
    final harvestTasksDone = activeTasks.any(
      (t) => (t.category == 'panen' || t.title.toLowerCase().contains('panen')) &&
          t.isDone,
    );
    double s6Ratio = 0.0;
    if (totalHarvestKg > 0 || cycle?.status == 'panen') {
      s6Ratio = 1.0;
    } else if (harvestTasksDone) {
      s6Ratio = 0.6;
    }
    final s6Detail = totalHarvestKg > 0
        ? 'Realisasi panen: ${totalHarvestKg.toStringAsFixed(0)} kg'
        : (harvestTasksDone
            ? 'Jadwal panen selesai, catat berat (kg)'
            : 'Belum ada hasil panen tercatat');

    // 7. Penjualan & Tutup Buku (10%)
    final totalIncome = cycleTransactions
        .where((t) => t.isIncome)
        .fold<double>(0, (s, t) => s + t.amountIdr);
    final totalExpense = cycleTransactions
        .where((t) => !t.isIncome)
        .fold<double>(0, (s, t) => s + t.amountIdr);
    double s7Ratio = 0.0;
    if (totalIncome > 0 && totalExpense > 0) {
      s7Ratio = 1.0;
    } else if (totalIncome > 0) {
      s7Ratio = 0.8;
    } else if (totalExpense > 0) {
      s7Ratio = 0.25;
    }
    final s7Detail = totalIncome > 0
        ? 'Pemasukan penjualan sudah tercatat'
        : (totalExpense > 0
            ? 'Biaya sudah dicatat, menunggu penjualan'
            : 'Belum ada catatan penjualan/keuangan');

    final stages = [
      LifecycleStageStat(
        stepNumber: 1,
        key: 'olah_lahan',
        title: 'Olah Lahan & Guludan',
        weightPercent: 15,
        ratio: s1Ratio.clamp(0.0, 1.0),
        detail: s1Detail,
      ),
      LifecycleStageStat(
        stepNumber: 2,
        key: 'bedengan',
        title: 'Bibit & Pembuatan Bedengan',
        weightPercent: 15,
        ratio: s2Ratio.clamp(0.0, 1.0),
        detail: s2Detail,
      ),
      LifecycleStageStat(
        stepNumber: 3,
        key: 'tanam',
        title: 'Penanaman & Penyulaman',
        weightPercent: 15,
        ratio: s3Ratio.clamp(0.0, 1.0),
        detail: s3Detail,
      ),
      LifecycleStageStat(
        stepNumber: 4,
        key: 'pemupukan',
        title: 'Pemupukan Dasar & Susulan',
        weightPercent: 15,
        ratio: s4Ratio.clamp(0.0, 1.0),
        detail: s4Detail,
      ),
      LifecycleStageStat(
        stepNumber: 5,
        key: 'perawatan',
        title: 'Perawatan, Penyiangan & Hama',
        weightPercent: 15,
        ratio: s5Ratio.clamp(0.0, 1.0),
        detail: s5Detail,
      ),
      LifecycleStageStat(
        stepNumber: 6,
        key: 'panen',
        title: 'Panen (Hasil kg)',
        weightPercent: 15,
        ratio: s6Ratio.clamp(0.0, 1.0),
        detail: s6Detail,
      ),
      LifecycleStageStat(
        stepNumber: 7,
        key: 'jual',
        title: 'Penjualan & Tutup Buku',
        weightPercent: 10,
        ratio: s7Ratio.clamp(0.0, 1.0),
        detail: s7Detail,
      ),
    ];

    final weightedSum = stages.fold<double>(
      0.0,
      (sum, st) => sum + (st.ratio * st.weightPercent),
    );
    final totalPct = weightedSum.round().clamp(0, 100);
    final currentStage = stages.firstWhere(
      (s) => s.percent < 100,
      orElse: () => stages.last,
    );

    return LifecycleProgressSummary(
      totalPercent: totalPct,
      currentStageTitle: totalPct >= 100
          ? 'Seluruh 7 tahap selesai!'
          : 'Tahap ${currentStage.stepNumber}: ${currentStage.title}',
      stages: stages,
    );
  }

  /// Menghitung ringkasan performa perbandingan antar lahan (Multi-Lahan).
  static List<PlotPerformanceSummary> computeMultiPlotPerformance({
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
    required List<FarmTransaction> transactions,
    required List<PlantingBed> beds,
  }) {
    final results = <PlotPerformanceSummary>[];
    for (final plot in plots) {
      final plotCycleIds =
          cycles.where((c) => c.plotId == plot.id).map((c) => c.id).toSet();
      final plotTxs =
          transactions.where((t) => plotCycleIds.contains(t.cycleId)).toList();
      final plotBeds =
          beds.where((b) => plotCycleIds.contains(b.cycleId)).toList();

      final expense = plotTxs
          .where((t) => !t.isIncome)
          .fold<double>(0, (s, t) => s + t.amountIdr);
      final income = plotTxs
          .where((t) => t.isIncome)
          .fold<double>(0, (s, t) => s + t.amountIdr);
      final txKg = plotTxs
          .where((t) => t.isIncome)
          .fold<double>(0, (s, t) => s + t.weightKg);
      final bedKg = plotBeds.fold<double>(0, (s, b) => s + b.harvestKg);
      final harvestKg = txKg > 0 ? txKg : bedKg;
      final tonPerHa =
          plot.areaHa > 0 ? (harvestKg / 1000.0) / plot.areaHa : 0.0;

      results.add(
        PlotPerformanceSummary(
          plot: plot,
          cycleCount: plotCycleIds.length,
          bedCount: plotBeds.length,
          totalExpenseIdr: expense,
          totalIncomeIdr: income,
          netProfitIdr: income - expense,
          totalHarvestKg: harvestKg,
          tonPerHa: tonPerHa,
        ),
      );
    }
    return results;
  }
}

class LifecycleStageStat {
  final int stepNumber;
  final String key;
  final String title;
  final int weightPercent;
  final double ratio;
  final String detail;

  const LifecycleStageStat({
    required this.stepNumber,
    required this.key,
    required this.title,
    required this.weightPercent,
    required this.ratio,
    required this.detail,
  });

  int get percent => (ratio * 100).round().clamp(0, 100);
}

class LifecycleProgressSummary {
  final int totalPercent;
  final String currentStageTitle;
  final List<LifecycleStageStat> stages;

  const LifecycleProgressSummary({
    required this.totalPercent,
    required this.currentStageTitle,
    required this.stages,
  });
}

class PlotPerformanceSummary {
  final Plot plot;
  final int cycleCount;
  final int bedCount;
  final double totalExpenseIdr;
  final double totalIncomeIdr;
  final double netProfitIdr;
  final double totalHarvestKg;
  final double tonPerHa;

  const PlotPerformanceSummary({
    required this.plot,
    required this.cycleCount,
    required this.bedCount,
    required this.totalExpenseIdr,
    required this.totalIncomeIdr,
    required this.netProfitIdr,
    required this.totalHarvestKg,
    required this.tonPerHa,
  });
}
