import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../data/database_helper.dart';
import '../models/models.dart';
import '../services/notification_service.dart';

class AppState extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  static const _uuid = Uuid();

  bool isLoading = true;
  FarmerProfile? farmer;
  List<Plot> plots = [];
  List<PlantingCycle> cycles = [];
  List<ScheduleTask> tasks = [];
  List<FarmTransaction> transactions = [];
  List<PestLog> pestLogs = [];

  String? selectedCycleId;

  PlantingCycle? get activeCycle {
    if (cycles.isEmpty) return null;
    if (selectedCycleId != null) {
      for (final c in cycles) {
        if (c.id == selectedCycleId) return c;
      }
    }
    return cycles.first;
  }

  Plot? plotForCycle(PlantingCycle? cycle) {
    if (cycle == null) return null;
    for (final p in plots) {
      if (p.id == cycle.plotId) return p;
    }
    return null;
  }

  List<PlantingCycle> cyclesForPlot(String plotId) =>
      cycles.where((c) => c.plotId == plotId).toList();

  List<ScheduleTask> tasksForCycle(String cycleId) =>
      tasks.where((t) => t.cycleId == cycleId).toList();

  List<FarmTransaction> transactionsForCycle(String cycleId) =>
      transactions.where((t) => t.cycleId == cycleId).toList();

  List<PestLog> pestLogsForCycle(String cycleId) =>
      pestLogs.where((l) => l.cycleId == cycleId).toList();

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();

    await refreshAll();
    if (farmer != null) {
      await NotificationService.instance.init(timezoneName: farmer!.timezone);
      await _syncNotifications();
    }

    isLoading = false;
    notifyListeners();
  }

  Future<void> refreshAll() async {
    farmer = await _db.getFarmerProfile();
    plots = await _db.getPlots();
    cycles = await _db.getCycles();
    tasks = await _db.getTasks();
    transactions = await _db.getTransactions();
    pestLogs = await _db.getPestLogs();

    if (cycles.isEmpty) {
      selectedCycleId = null;
    } else if (selectedCycleId == null ||
        !cycles.any((c) => c.id == selectedCycleId)) {
      selectedCycleId = cycles.first.id;
    }
    notifyListeners();
  }

  void selectCycle(String cycleId) {
    selectedCycleId = cycleId;
    notifyListeners();
  }

  Future<void> _syncNotifications() async {
    final map = <String, String>{};
    for (final c in cycles) {
      final p = plotForCycle(c);
      map[c.id] = p != null ? '${p.name} (${c.name})' : c.name;
    }
    await NotificationService.instance.syncAllTasks(
      tasks: tasks,
      cycleToPlotName: map,
    );
  }

  // ---------------- PROFILE ----------------

  Future<void> updateFarmerProfile({
    required String name,
    required String farmerGroup,
    required String village,
    required String timezone,
  }) async {
    final current = farmer ?? await _db.getFarmerProfile();
    final updated = current.copyWith(
      name: name.trim(),
      farmerGroup: farmerGroup.trim(),
      village: village.trim(),
      timezone: timezone,
    );
    await _db.saveFarmerProfile(updated);
    NotificationService.instance.setTimezone(timezone);
    await refreshAll();
    await _syncNotifications();
  }

  // ---------------- PLOTS & CYCLES ----------------

  Future<void> savePlot({
    String? existingId,
    required String name,
    required double areaHa,
    required String soilType,
    double? soilPh,
    required String locationNote,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final farmerId = (farmer ?? await _db.getFarmerProfile()).id;
    final plot = Plot(
      id: existingId ?? _uuid.v4(),
      farmerId: farmerId,
      name: name.trim(),
      areaHa: areaHa,
      soilType: soilType.trim(),
      soilPh: soilPh,
      locationNote: locationNote.trim(),
      updatedAt: nowIso,
    );
    await _db.upsertPlot(plot);
    await refreshAll();
  }

  Future<void> deletePlot(String plotId) async {
    await _db.softDeletePlot(plotId);
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> createCycle({
    required Plot plot,
    required String name,
    required String variety,
    required int spacingRowCm,
    required int spacingColCm,
    required DateTime plantingDate,
    required String targetUsage,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final cycle = PlantingCycle(
      id: _uuid.v4(),
      plotId: plot.id,
      name: name.trim(),
      variety: variety.trim(),
      spacingRowCm: spacingRowCm,
      spacingColCm: spacingColCm,
      plantingDate:
          DateTime(plantingDate.year, plantingDate.month, plantingDate.day),
      targetUsage: targetUsage.trim(),
      status: 'aktif',
      updatedAt: nowIso,
    );
    await _db.createCycleWithSchedule(cycle: cycle, areaHa: plot.areaHa);
    selectedCycleId = cycle.id;
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> toggleCycleStatus(PlantingCycle cycle) async {
    final nextStatus = cycle.status == 'aktif' ? 'panen' : 'aktif';
    await _db.updateCycle(cycle.copyWith(status: nextStatus));
    await refreshAll();
  }

  Future<void> regenerateSchedule(PlantingCycle cycle) async {
    final plot = plotForCycle(cycle);
    await _db.regenerateScheduleForCycle(
      cycle: cycle,
      areaHa: plot?.areaHa ?? 0.5,
    );
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> deleteCycle(String cycleId) async {
    await _db.softDeleteCycle(cycleId);
    await refreshAll();
    await _syncNotifications();
  }

  // ---------------- SCHEDULE TASKS ----------------

  Future<void> toggleTaskDone(ScheduleTask task) async {
    final updated = task.copyWith(isDone: !task.isDone);
    await _db.upsertTask(updated);
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> toggleTaskNotification(ScheduleTask task) async {
    final updated = task.copyWith(notifyEnabled: !task.notifyEnabled);
    await _db.upsertTask(updated);
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> addCustomTask({
    required String cycleId,
    required String title,
    required String category,
    required DateTime dueDate,
    required String notes,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final id = _uuid.v4();
    final task = ScheduleTask(
      id: id,
      cycleId: cycleId,
      title: title.trim(),
      category: category,
      dueDate: DateTime(dueDate.year, dueDate.month, dueDate.day),
      notes: notes.trim(),
      isDone: false,
      notifyEnabled: true,
      notificationId: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      updatedAt: nowIso,
    );
    await _db.upsertTask(task);
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> updateTask({
    required ScheduleTask existing,
    required String title,
    required String category,
    required DateTime dueDate,
    required String notes,
  }) async {
    final updated = existing.copyWith(
      title: title.trim(),
      category: category,
      dueDate: DateTime(dueDate.year, dueDate.month, dueDate.day),
      notes: notes.trim(),
    );
    await _db.upsertTask(updated);
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> deleteTask(ScheduleTask task) async {
    await NotificationService.instance.cancelTaskReminder(task.notificationId);
    await _db.softDeleteTask(task.id);
    await refreshAll();
  }

  // ---------------- TRANSACTIONS ----------------

  Future<void> addTransaction({
    required String cycleId,
    required String type,
    required String category,
    required double amountIdr,
    double weightKg = 0,
    String salesChannel = '',
    required DateTime txDate,
    String note = '',
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final tx = FarmTransaction(
      id: _uuid.v4(),
      cycleId: cycleId,
      type: type,
      category: category,
      amountIdr: amountIdr,
      weightKg: weightKg,
      salesChannel: salesChannel,
      txDate: txDate,
      note: note.trim(),
      updatedAt: nowIso,
    );
    await _db.insertTransaction(tx);
    await refreshAll();
  }

  Future<void> deleteTransaction(String txId) async {
    await _db.softDeleteTransaction(txId);
    await refreshAll();
  }

  // ---------------- PEST LOGS ----------------

  Future<void> addPestLog({
    required String cycleId,
    required List<String> symptomIds,
    required String suspectedPest,
    required int matchScore,
    String? photoPath,
    required String aiLabel,
    String actionTaken = '',
    String note = '',
  }) async {
    final now = DateTime.now();
    final log = PestLog(
      id: _uuid.v4(),
      cycleId: cycleId,
      observedAt: now,
      symptomIds: symptomIds,
      suspectedPest: suspectedPest,
      matchScore: matchScore,
      photoPath: photoPath,
      aiLabel: aiLabel,
      actionTaken: actionTaken.trim(),
      note: note.trim(),
      updatedAt: now.toUtc().toIso8601String(),
    );
    await _db.insertPestLog(log);
    await refreshAll();
  }

  Future<void> deletePestLog(String logId) async {
    await _db.softDeletePestLog(logId);
    await refreshAll();
  }

  // ---------------- BACKUP ----------------

  Future<String> exportBackupJson() => _db.exportAllDataAsJson();
}
