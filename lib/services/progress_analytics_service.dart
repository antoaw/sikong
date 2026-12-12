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
}
