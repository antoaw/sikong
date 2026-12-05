import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../data/database_helper.dart';
import '../models/models.dart';
import '../services/cloud_sync_service.dart';
import '../services/notification_service.dart';

class AppState extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  static const _uuid = Uuid();

  bool isLoading = true;
  bool isAuthenticated = true;

  FarmerProfile? farmer;
  List<Plot> plots = [];
  List<PlantingCycle> cycles = [];
  List<ScheduleTask> tasks = [];
  List<FarmTransaction> transactions = [];
  List<PestLog> pestLogs = [];
  List<InventoryItem> inventoryItems = [];
  List<SeedStock> seedStocks = [];
  List<BuyerPrice> buyerPrices = [];
  List<GroupMember> groupMembers = [];

  String supabaseUrl = '';
  String supabaseAnonKey = '';
  String lastSyncedAt = '';
  int pendingSyncCount = 0;

  String? selectedCycleId;

  static String hashPassword(String plain) {
    if (plain.isEmpty) return '';
    return sha256.convert(utf8.encode(plain)).toString();
  }

  double get totalPlotsAreaHa =>
      plots.fold<double>(0, (sum, p) => sum + p.areaHa);

  double get totalGroupAreaHa =>
      totalPlotsAreaHa +
      groupMembers.fold<double>(0, (sum, m) => sum + m.areaHa);

  double get totalInventoryValue =>
      inventoryItems.fold<double>(0, (sum, item) => sum + item.totalPriceIdr);

  int get totalInventoryUnits =>
      inventoryItems.fold<int>(0, (sum, item) => sum + item.quantity);

  double get totalSeedValue =>
      seedStocks.fold<double>(0, (sum, s) => sum + s.totalPriceIdr);

  int get totalSeedQuantity =>
      seedStocks.fold<int>(0, (sum, s) => sum + s.quantity);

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
      if (farmer!.requireLogin && farmer!.passwordHash.isNotEmpty) {
        isAuthenticated = false;
      }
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
    inventoryItems = await _db.getInventoryItems();
    seedStocks = await _db.getSeedStocks();
    buyerPrices = await _db.getBuyerPrices();
    groupMembers = await _db.getGroupMembers();

    supabaseUrl = await _db.getSetting('supabase_url');
    supabaseAnonKey = await _db.getSetting('supabase_anon_key');
    lastSyncedAt = await _db.getSetting('last_synced_at');
    pendingSyncCount = await _db.countPendingSyncRecords();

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

  bool login(String username, String password) {
    final current = farmer;
    if (current == null) return false;
    final userOk =
        username.trim().toLowerCase() == current.username.trim().toLowerCase();
    final passOk = hashPassword(password) == current.passwordHash;
    if (userOk && passOk) {
      isAuthenticated = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  void logout() {
    if (farmer != null && farmer!.passwordHash.isNotEmpty) {
      isAuthenticated = false;
      notifyListeners();
    }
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
    double? totalLandHa,
    String? photoPath,
    String? username,
    String? newPassword,
    bool? requireLogin,
  }) async {
    final current = farmer ?? await _db.getFarmerProfile();
    final resolvedHash = (newPassword != null && newPassword.isNotEmpty)
        ? hashPassword(newPassword)
        : current.passwordHash;
    final resolvedRequireLogin =
        resolvedHash.isEmpty ? false : (requireLogin ?? current.requireLogin);

    final updated = current.copyWith(
      name: name.trim(),
      farmerGroup: farmerGroup.trim(),
      village: village.trim(),
      timezone: timezone,
      totalLandHa: totalLandHa ?? current.totalLandHa,
      photoPath: photoPath ?? current.photoPath,
      username: (username != null && username.trim().isNotEmpty)
          ? username.trim()
          : current.username,
      passwordHash: resolvedHash,
      requireLogin: resolvedRequireLogin,
    );
    await _db.saveFarmerProfile(updated);
    NotificationService.instance.setTimezone(timezone);
    await refreshAll();
    await _syncNotifications();
  }

  // ---------------- PLOTS & CYCLES (+ MUTASI STOK BIBIT) ----------------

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
    String? deductSeedStockId,
    int deductSeedQty = 0,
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

    // Mutasi stok bibit otomatis jika petani memilih ambil dari stok jenis bibit
    if (deductSeedStockId != null && deductSeedQty > 0) {
      for (final stock in seedStocks) {
        if (stock.id == deductSeedStockId) {
          final remaining =
              (stock.quantity - deductSeedQty).clamp(0, stock.quantity);
          await _db.upsertSeedStock(stock.copyWith(quantity: remaining));
          break;
        }
      }
    }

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

  // ---------------- TRANSACTIONS (TAMBAH + EDIT + HAPUS) ----------------

  Future<void> saveTransaction({
    String? existingId,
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
      id: existingId ?? _uuid.v4(),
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
    await _db.upsertTransaction(tx);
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

  // ---------------- INVENTORY ITEMS ----------------

  Future<void> saveInventoryItem({
    String? existingId,
    required String name,
    required double priceIdr,
    required int quantity,
    required String condition,
    required String note,
    String? photoPath,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final item = InventoryItem(
      id: existingId ?? _uuid.v4(),
      name: name.trim(),
      priceIdr: priceIdr,
      quantity: quantity,
      condition: condition,
      note: note.trim(),
      photoPath: photoPath,
      updatedAt: nowIso,
    );
    await _db.upsertInventoryItem(item);
    await refreshAll();
  }

  Future<void> deleteInventoryItem(String id) async {
    await _db.softDeleteInventoryItem(id);
    await refreshAll();
  }

  // ---------------- SEED STOCKS ----------------

  Future<void> saveSeedStock({
    String? existingId,
    required String seedType,
    required int quantity,
    required String origin,
    required double priceIdr,
    required String condition,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final stock = SeedStock(
      id: existingId ?? _uuid.v4(),
      seedType: seedType.trim(),
      quantity: quantity,
      origin: origin.trim(),
      priceIdr: priceIdr,
      condition: condition,
      updatedAt: nowIso,
    );
    await _db.upsertSeedStock(stock);
    await refreshAll();
  }

  Future<void> deleteSeedStock(String id) async {
    await _db.softDeleteSeedStock(id);
    await refreshAll();
  }

  // ---------------- BUYER PRICES ----------------

  Future<void> saveBuyerPrice({
    String? existingId,
    required String buyerName,
    required String productType,
    required double pricePerKg,
    required String location,
    required String whatsappPhone,
    required DateTime recordedAt,
    required String note,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final item = BuyerPrice(
      id: existingId ?? _uuid.v4(),
      buyerName: buyerName.trim(),
      productType: productType,
      pricePerKg: pricePerKg,
      location: location.trim(),
      whatsappPhone: whatsappPhone.trim(),
      recordedAt: recordedAt,
      note: note.trim(),
      updatedAt: nowIso,
    );
    await _db.upsertBuyerPrice(item);
    await refreshAll();
  }

  Future<void> deleteBuyerPrice(String id) async {
    await _db.softDeleteBuyerPrice(id);
    await refreshAll();
  }

  // ---------------- GROUP MEMBERS ----------------

  Future<void> saveGroupMember({
    String? existingId,
    required String memberName,
    required double areaHa,
    required String variety,
    required DateTime plantingDate,
    required double estimatedHarvestTon,
    required String whatsappPhone,
    required String note,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final member = GroupMember(
      id: existingId ?? _uuid.v4(),
      memberName: memberName.trim(),
      areaHa: areaHa,
      variety: variety.trim(),
      plantingDate:
          DateTime(plantingDate.year, plantingDate.month, plantingDate.day),
      estimatedHarvestTon: estimatedHarvestTon,
      whatsappPhone: whatsappPhone.trim(),
      note: note.trim(),
      updatedAt: nowIso,
    );
    await _db.upsertGroupMember(member);
    await refreshAll();
  }

  Future<void> deleteGroupMember(String id) async {
    await _db.softDeleteGroupMember(id);
    await refreshAll();
  }

  // ---------------- CLOUD SYNC & BACKUP RESTORE ----------------

  Future<void> saveCloudConfig({
    required String url,
    required String anonKey,
  }) async {
    await _db.setSetting('supabase_url', url.trim());
    await _db.setSetting('supabase_anon_key', anonKey.trim());
    await refreshAll();
  }

  Future<CloudSyncResult> syncToCloudNow() async {
    final result = await CloudSyncService.pushPendingToSupabase(
      supabaseUrl: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
    await refreshAll();
    return result;
  }

  Future<String> exportBackupJson() => _db.exportAllDataAsJson();

  Future<int> restoreBackupJson(String jsonContent) async {
    final count = await _db.importAllDataFromJson(jsonContent);
    await refreshAll();
    await _syncNotifications();
    return count;
  }
}
