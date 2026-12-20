import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../data/database_helper.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/notification_service.dart';
import '../services/report_service.dart';
import '../services/zip_backup_service.dart';

class AppState extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  static const _uuid = Uuid();

  bool isLoading = true;
  bool isAuthenticated = true;

  FarmerProfile? farmer;
  List<Plot> plots = [];
  List<PlantingCycle> cycles = [];
  List<PlantingBed> beds = [];
  List<ScheduleTask> tasks = [];
  List<FarmTransaction> transactions = [];
  List<PestLog> pestLogs = [];
  List<InventoryItem> inventoryItems = [];
  List<SeedStock> seedStocks = [];
  List<BuyerPrice> buyerPrices = [];
  List<GroupMember> groupMembers = [];
  List<ActivityLogEntry> activityLogs = [];

  String supabaseUrl = '';
  String supabaseAnonKey = '';
  String lastSyncedAt = '';
  int pendingSyncCount = 0;
  bool syncAllowCellularPhotos = false;
  List<String> syncConflictLog = [];

  String lastBackupAt = '';
  int unsavedSinceBackupCount = 0;

  String pplName = '';
  String pplPhone = '';
  int datasetTargetPerClass = AppConfig.defaultDatasetTargetPerClass;
  bool hidePhotoGuide = false;
  bool notificationsEnabled = true;
  bool hasSeenTour = true;
  String reportPrefsJson = '';
  Map<String, dynamic>? lastImportUndo;

  String? selectedCycleId;

  int get daysSinceLastBackup {
    if (lastBackupAt.isEmpty) return -1;
    final dt = DateTime.tryParse(lastBackupAt);
    if (dt == null) return -1;
    return DateTime.now().difference(dt.toLocal()).inDays;
  }

  bool get shouldShowBackupReminder {
    if (unsavedSinceBackupCount <= 0) return false;
    if (lastBackupAt.isEmpty) return true;
    return daysSinceLastBackup >= 14;
  }

  /// Cek apakah total pokok bedengan melebihi stok bibit tersedia.
  ({int stock, int totalNeeded, int shortage}) checkSeedStockForBed({
    required String cycleId,
    required int newPlantCount,
    String? editingBedId,
  }) {
    final existingNeeded = beds
        .where((b) => b.cycleId == cycleId && b.id != editingBedId)
        .fold<int>(0, (sum, b) => sum + b.plantCount);
    final totalNeeded = existingNeeded + newPlantCount;
    final stock = totalSeedQuantity;
    final shortage = totalNeeded > stock ? totalNeeded - stock : 0;
    return (stock: stock, totalNeeded: totalNeeded, shortage: shortage);
  }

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

  List<PlantingBed> bedsForCycle(String cycleId) =>
      beds.where((b) => b.cycleId == cycleId).toList();

  List<ScheduleTask> tasksForCycle(String cycleId) =>
      tasks.where((t) => t.cycleId == cycleId).toList();

  List<FarmTransaction> transactionsForCycle(String cycleId) =>
      transactions.where((t) => t.cycleId == cycleId).toList();

  List<PestLog> pestLogsForCycle(String cycleId) =>
      pestLogs.where((l) => l.cycleId == cycleId).toList();

  int get totalDocumentationPhotos {
    var count = 0;
    if (farmer?.photoPath != null && farmer!.photoPath!.trim().isNotEmpty) {
      count += 1;
    }
    for (final b in beds) {
      count += b.allPhotos.length;
    }
    for (final tx in transactions) {
      count += tx.photos.length;
    }
    for (final it in inventoryItems) {
      count += it.allPhotos.length;
    }
    for (final p in pestLogs) {
      count += p.allPhotos.length;
    }
    return count;
  }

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
    beds = await _db.getBeds();
    tasks = await _db.getTasks();
    transactions = await _db.getTransactions();
    pestLogs = await _db.getPestLogs();
    inventoryItems = await _db.getInventoryItems();
    seedStocks = await _db.getSeedStocks();
    buyerPrices = await _db.getBuyerPrices();
    groupMembers = await _db.getGroupMembers();
    activityLogs = await _db.getActivityLogs();

    supabaseUrl = await _db.getSetting('supabase_url');
    supabaseAnonKey = await _db.getSetting('supabase_anon_key');
    lastSyncedAt = await _db.getSetting('last_synced_at');
    pendingSyncCount = await _db.countPendingSyncRecords();
    syncAllowCellularPhotos =
        (await _db.getSetting('sync_allow_cellular_photos')) == '1';
    final rawConflicts = await _db.getSetting('sync_conflict_log');
    if (rawConflicts.isNotEmpty) {
      try {
        syncConflictLog = List<String>.from(jsonDecode(rawConflicts) as List);
      } catch (_) {
        syncConflictLog = [];
      }
    } else {
      syncConflictLog = [];
    }

    lastBackupAt = await _db.getSetting('last_backup_at');
    unsavedSinceBackupCount =
        await _db.countRecordsUpdatedSince(lastBackupAt.isEmpty ? null : lastBackupAt);

    pplName = await _db.getSetting('ppl_name');
    pplPhone = await _db.getSetting('ppl_phone');
    final targetStr = await _db.getSetting('dataset_target_per_class');
    datasetTargetPerClass =
        int.tryParse(targetStr) ?? AppConfig.defaultDatasetTargetPerClass;
    if (datasetTargetPerClass < 5) {
      datasetTargetPerClass = AppConfig.defaultDatasetTargetPerClass;
    }
    hidePhotoGuide = (await _db.getSetting('hide_photo_guide')) == '1';
    final notifStr = await _db.getSetting('notifications_enabled');
    notificationsEnabled = notifStr != '0';
    hasSeenTour = (await _db.getSetting('tour_seen_v16')) == '1';
    reportPrefsJson = await _db.getSetting('report_prefs_json');
    final undoRaw = await _db.getSetting('last_import_undo');
    if (undoRaw.isNotEmpty) {
      try {
        lastImportUndo = jsonDecode(undoRaw) as Map<String, dynamic>;
      } catch (_) {
        lastImportUndo = null;
      }
    } else {
      lastImportUndo = null;
    }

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

  Future<void> _recordActivity({
    required String category,
    required String action,
    required String title,
    String detail = '',
  }) async {
    final now = DateTime.now();
    final entry = ActivityLogEntry(
      id: _uuid.v4(),
      timestamp: now,
      category: category,
      action: action,
      title: title.trim(),
      detail: detail.trim(),
      updatedAt: now.toUtc().toIso8601String(),
    );
    await _db.insertActivityLog(entry);
  }

  Future<void> logActivity({
    required String category,
    required String action,
    required String title,
    String detail = '',
  }) async {
    await _recordActivity(
      category: category,
      action: action,
      title: title,
      detail: detail,
    );
    await refreshAll();
  }

  Future<void> deleteActivityLog(String id) async {
    await _db.softDeleteActivityLog(id);
    await refreshAll();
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
      globalEnabled: notificationsEnabled,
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
    await _recordActivity(
      category: 'sistem',
      action: 'ubah',
      title: 'Memperbarui profil petani',
      detail: '${updated.name} (${updated.totalLandHa} ha)',
    );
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
    await _recordActivity(
      category: 'kebun',
      action: existingId == null ? 'tambah' : 'ubah',
      title: existingId == null ? 'Tambah petak: ${plot.name}' : 'Edit petak: ${plot.name}',
      detail: 'Luas ${plot.areaHa} ha • pH ${plot.soilPh?.toStringAsFixed(1) ?? '-'}',
    );
    await refreshAll();
  }

  Future<void> deletePlot(String plotId) async {
    String plotName = 'Petak';
    for (final p in plots) {
      if (p.id == plotId) plotName = p.name;
    }
    await _db.softDeletePlot(plotId);
    await _recordActivity(
      category: 'kebun',
      action: 'hapus',
      title: 'Hapus petak: $plotName',
    );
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
      variety: AppConfig.cleanVarietyName(variety),
      spacingRowCm: spacingRowCm,
      spacingColCm: spacingColCm,
      plantingDate:
          DateTime(plantingDate.year, plantingDate.month, plantingDate.day),
      targetUsage: targetUsage.trim(),
      status: 'aktif',
      updatedAt: nowIso,
    );
    await _db.createCycleWithSchedule(cycle: cycle, areaHa: plot.areaHa);

    var seedNote = '';
    if (deductSeedStockId != null && deductSeedQty > 0) {
      for (final stock in seedStocks) {
        if (stock.id == deductSeedStockId) {
          final remaining =
              (stock.quantity - deductSeedQty).clamp(0, stock.quantity);
          await _db.upsertSeedStock(stock.copyWith(quantity: remaining));
          seedNote = ' • Potong stok ${stock.seedType}: $deductSeedQty stek';
          break;
        }
      }
    }

    await _recordActivity(
      category: 'kebun',
      action: 'tambah',
      title: 'Buat periode tanam: ${cycle.name}',
      detail: '${plot.name} • Varietas ${cycle.variety}$seedNote',
    );
    selectedCycleId = cycle.id;
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> toggleCycleStatus(PlantingCycle cycle) async {
    final nextStatus = cycle.status == 'aktif' ? 'panen' : 'aktif';
    await _db.updateCycle(cycle.copyWith(status: nextStatus));
    await _recordActivity(
      category: 'kebun',
      action: 'ubah',
      title: 'Status periode ${cycle.name}: ${nextStatus.toUpperCase()}',
    );
    await refreshAll();
  }

  Future<void> updateCycleDetails({
    required PlantingCycle existing,
    required double areaHa,
    required String name,
    required String variety,
    required int spacingRowCm,
    required int spacingColCm,
    required DateTime plantingDate,
    required String targetUsage,
    bool regenerateSchedule = false,
  }) async {
    final updated = existing.copyWith(
      name: name.trim(),
      variety: AppConfig.cleanVarietyName(variety),
      spacingRowCm: spacingRowCm,
      spacingColCm: spacingColCm,
      plantingDate:
          DateTime(plantingDate.year, plantingDate.month, plantingDate.day),
      targetUsage: targetUsage.trim(),
    );
    await _db.updateCycle(updated);
    if (regenerateSchedule) {
      await _db.regenerateScheduleForCycle(cycle: updated, areaHa: areaHa);
    }
    await _recordActivity(
      category: 'kebun',
      action: 'ubah',
      title: 'Edit siklus tanam: ${updated.name}',
      detail: 'Varietas ${updated.variety} • ${updated.spacingRowCm}x${updated.spacingColCm} cm',
    );
    await refreshAll();
    if (regenerateSchedule) {
      await _syncNotifications();
    }
  }

  Future<void> regenerateSchedule(PlantingCycle cycle) async {
    final plot = plotForCycle(cycle);
    await _db.regenerateScheduleForCycle(
      cycle: cycle,
      areaHa: plot?.areaHa ?? 0.5,
    );
    await _recordActivity(
      category: 'jadwal',
      action: 'ubah',
      title: 'Buat ulang jadwal otomatis: ${cycle.name}',
    );
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> deleteCycle(String cycleId) async {
    String cycleName = 'Siklus';
    for (final c in cycles) {
      if (c.id == cycleId) cycleName = c.name;
    }
    await _db.softDeleteCycle(cycleId);
    await _recordActivity(
      category: 'kebun',
      action: 'hapus',
      title: 'Hapus periode tanam: $cycleName',
    );
    await refreshAll();
    await _syncNotifications();
  }

  // ---------------- PLANTING BEDS (BEDENGAN UJI COBA) ----------------

  Future<void> saveBed({
    String? existingId,
    required String cycleId,
    required String bedName,
    required int plantCount,
    required String seedVariety,
    required String fertilizerType,
    required String fertilizerDetail,
    required double treatmentCostIdr,
    required DateTime plantedDate,
    int harvestedPlants = 0,
    double harvestKg = 0,
    double harvestPricePerKg = 1800,
    String qualityNote = '',
    String? photoPath,
    List<PhotoAttachment>? photos,
    String note = '',
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final resolvedPhotos = photos ??
        (photoPath != null && photoPath.isNotEmpty
            ? [PhotoAttachment(path: photoPath, takenAt: plantedDate)]
            : const <PhotoAttachment>[]);
    final bed = PlantingBed(
      id: existingId ?? _uuid.v4(),
      cycleId: cycleId,
      bedName: bedName.trim(),
      plantCount: plantCount,
      seedVariety: seedVariety.trim(),
      fertilizerType: fertilizerType,
      fertilizerDetail: fertilizerDetail.trim(),
      treatmentCostIdr: treatmentCostIdr,
      plantedDate:
          DateTime(plantedDate.year, plantedDate.month, plantedDate.day),
      harvestedPlants: harvestedPlants,
      harvestKg: harvestKg,
      harvestPricePerKg: harvestPricePerKg <= 0 ? 1800 : harvestPricePerKg,
      qualityNote: qualityNote.trim(),
      photoPath: resolvedPhotos.isNotEmpty ? resolvedPhotos.first.path : null,
      photos: resolvedPhotos,
      note: note.trim(),
      updatedAt: nowIso,
    );
    await _db.upsertBed(bed);
    final harvestDesc = bed.isHarvested
        ? ' • Panen ${bed.harvestKg.toStringAsFixed(0)} kg (${bed.kgPerPlant.toStringAsFixed(2)} kg/pokok)'
        : '';
    final photoDesc =
        resolvedPhotos.isNotEmpty ? ' • ${resolvedPhotos.length} foto' : '';
    await _recordActivity(
      category: 'bedengan',
      action: existingId == null ? 'tambah' : 'ubah',
      title: existingId == null
          ? 'Tambah ${bed.bedName} (${bed.plantCount} pokok)'
          : 'Update ${bed.bedName}',
      detail:
          'Bibit: ${bed.seedVariety} • ${bed.fertilizerType} • Biaya ${ReportService.formatRupiah(bed.treatmentCostIdr)}$harvestDesc$photoDesc',
    );
    await refreshAll();
  }

  Future<void> deleteBed(PlantingBed bed) async {
    await _db.softDeleteBed(bed.id);
    await _recordActivity(
      category: 'bedengan',
      action: 'hapus',
      title: 'Hapus ${bed.bedName}',
      detail: '${bed.plantCount} pokok • ${bed.seedVariety}',
    );
    await refreshAll();
  }

  // ---------------- SCHEDULE TASKS ----------------

  Future<void> toggleTaskDone(
    ScheduleTask task, {
    DateTime? completedAt,
  }) async {
    final nextDone = !task.isDone;
    final updated = task.copyWith(
      isDone: nextDone,
      status: nextDone ? 'done' : 'pending',
      completedAt: nextDone ? (completedAt ?? DateTime.now()) : null,
      clearCompletedAt: !nextDone,
    );
    await _db.upsertTask(updated);
    await _recordActivity(
      category: 'jadwal',
      action: updated.isDone ? 'selesai' : 'ubah',
      title: updated.isDone
          ? 'Selesai jadwal: ${task.title}'
          : 'Batal selesai jadwal: ${task.title}',
    );
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> setTaskCancelled(ScheduleTask task, bool cancelled) async {
    final updated = task.copyWith(
      isDone: false,
      status: cancelled ? 'cancelled' : 'pending',
      clearCompletedAt: true,
    );
    await _db.upsertTask(updated);
    await _recordActivity(
      category: 'jadwal',
      action: 'ubah',
      title: cancelled
          ? 'Batalkan jadwal: ${task.title}'
          : 'Aktifkan kembali jadwal: ${task.title}',
    );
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
    await _recordActivity(
      category: 'jadwal',
      action: 'tambah',
      title: 'Tambah jadwal: ${task.title}',
      detail: 'Kategori: $category',
    );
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
    await _recordActivity(
      category: 'jadwal',
      action: 'ubah',
      title: 'Edit jadwal: ${updated.title}',
    );
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> deleteTask(ScheduleTask task) async {
    await NotificationService.instance.cancelTaskReminder(task.notificationId);
    await _db.softDeleteTask(task.id);
    await _recordActivity(
      category: 'jadwal',
      action: 'hapus',
      title: 'Hapus jadwal: ${task.title}',
    );
    await refreshAll();
  }

  // ---------------- TRANSACTIONS ----------------

  Future<void> saveTransaction({
    String? existingId,
    required String cycleId,
    required String type,
    required String category,
    required double amountIdr,
    double weightKg = 0,
    String salesChannel = '',
    String buyerName = '',
    required DateTime txDate,
    String note = '',
    List<PhotoAttachment> photos = const [],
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
      buyerName: buyerName.trim(),
      txDate: txDate,
      note: note.trim(),
      photos: photos,
      updatedAt: nowIso,
    );
    await _db.upsertTransaction(tx);
    final label = tx.isIncome
        ? (salesChannel.isNotEmpty ? salesChannel : 'Panen')
        : category;
    final photoDesc = photos.isNotEmpty ? ' • ${photos.length} foto' : '';
    await _recordActivity(
      category: 'keuangan',
      action: existingId == null ? 'tambah' : 'ubah',
      title: '${tx.isIncome ? 'Catat pemasukan' : 'Catat biaya'}: $label',
      detail:
          '${ReportService.formatRupiah(amountIdr)}${weightKg > 0 ? ' • ${weightKg.toStringAsFixed(0)} kg' : ''}$photoDesc',
    );
    await refreshAll();
  }

  Future<void> deleteTransaction(String txId) async {
    String desc = 'Transaksi';
    for (final t in transactions) {
      if (t.id == txId) {
        desc = '${t.category} (${ReportService.formatRupiah(t.amountIdr)})';
      }
    }
    await _db.softDeleteTransaction(txId);
    await _recordActivity(
      category: 'keuangan',
      action: 'hapus',
      title: 'Hapus transaksi: $desc',
    );
    await refreshAll();
  }

  // ---------------- PEST LOGS ----------------

  Future<void> addPestLog({
    required String cycleId,
    required List<String> symptomIds,
    required String suspectedPest,
    required int matchScore,
    String? photoPath,
    List<PhotoAttachment>? photos,
    String aiLabel = '',
    String manualLabel = '',
    String plantPart = '',
    int plantAgeDays = 0,
    String weather = '',
    int symptomAgeDays = 0,
    String actionTaken = '',
    String note = '',
  }) async {
    final now = DateTime.now();
    final resolvedPhotos = photos ??
        (photoPath != null && photoPath.isNotEmpty
            ? [PhotoAttachment(path: photoPath, takenAt: now)]
            : const <PhotoAttachment>[]);
    final log = PestLog(
      id: _uuid.v4(),
      cycleId: cycleId,
      observedAt: now,
      symptomIds: symptomIds,
      suspectedPest: suspectedPest,
      matchScore: matchScore,
      photoPath: resolvedPhotos.isNotEmpty ? resolvedPhotos.first.path : null,
      photos: resolvedPhotos,
      aiLabel: AppConfig.aiModelEnabled ? aiLabel : '',
      manualLabel: manualLabel.trim(),
      plantPart: plantPart.trim(),
      plantAgeDays: plantAgeDays,
      weather: weather.trim(),
      symptomAgeDays: symptomAgeDays,
      actionTaken: actionTaken.trim(),
      note: note.trim(),
      updatedAt: now.toUtc().toIso8601String(),
    );
    await _db.insertPestLog(log);
    final labelInfo = log.manualLabel.isNotEmpty
        ? 'Label manual: ${log.manualLabel}'
        : 'Tanpa label manual';
    await _recordActivity(
      category: 'hama',
      action: 'tambah',
      title: 'Catat hama/penyakit: $suspectedPest',
      detail:
          '$labelInfo${resolvedPhotos.isNotEmpty ? ' • ${resolvedPhotos.length} foto' : ''}',
    );
    await refreshAll();
  }

  Future<void> deletePestLog(String logId) async {
    await _db.softDeletePestLog(logId);
    await _recordActivity(
      category: 'hama',
      action: 'hapus',
      title: 'Hapus catatan hama/penyakit',
    );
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
    List<PhotoAttachment>? photos,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final resolvedPhotos = photos ??
        (photoPath != null && photoPath.isNotEmpty
            ? [PhotoAttachment(path: photoPath, takenAt: DateTime.now())]
            : const <PhotoAttachment>[]);
    final item = InventoryItem(
      id: existingId ?? _uuid.v4(),
      name: name.trim(),
      priceIdr: priceIdr,
      quantity: quantity,
      condition: condition,
      note: note.trim(),
      photoPath: resolvedPhotos.isNotEmpty ? resolvedPhotos.first.path : null,
      photos: resolvedPhotos,
      updatedAt: nowIso,
    );
    await _db.upsertInventoryItem(item);
    final photoDesc =
        resolvedPhotos.isNotEmpty ? ' • ${resolvedPhotos.length} foto' : '';
    await _recordActivity(
      category: 'inventaris',
      action: existingId == null ? 'tambah' : 'ubah',
      title: '${existingId == null ? 'Tambah' : 'Edit'} inventaris: ${item.name}',
      detail:
          '${item.quantity} unit x ${ReportService.formatRupiah(item.priceIdr)} • $condition$photoDesc',
    );
    await refreshAll();
  }

  Future<void> deleteInventoryItem(String id) async {
    String name = 'Barang';
    for (final it in inventoryItems) {
      if (it.id == id) name = it.name;
    }
    await _db.softDeleteInventoryItem(id);
    await _recordActivity(
      category: 'inventaris',
      action: 'hapus',
      title: 'Hapus inventaris: $name',
    );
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
    await _recordActivity(
      category: 'bibit',
      action: existingId == null ? 'tambah' : 'ubah',
      title: '${existingId == null ? 'Tambah' : 'Edit'} bibit: ${stock.seedType}',
      detail:
          '${stock.quantity} stek • Asal: ${stock.origin.isEmpty ? '-' : stock.origin}',
    );
    await refreshAll();
  }

  Future<void> deleteSeedStock(String id) async {
    String name = 'Bibit';
    for (final s in seedStocks) {
      if (s.id == id) name = s.seedType;
    }
    await _db.softDeleteSeedStock(id);
    await _recordActivity(
      category: 'bibit',
      action: 'hapus',
      title: 'Hapus stok bibit: $name',
    );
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
    await _recordActivity(
      category: 'bisnis',
      action: existingId == null ? 'tambah' : 'ubah',
      title: 'Catat harga pembeli: ${item.buyerName}',
      detail: '$productType • ${ReportService.formatRupiah(pricePerKg)}/kg',
    );
    await refreshAll();
  }

  Future<void> deleteBuyerPrice(String id) async {
    await _db.softDeleteBuyerPrice(id);
    await _recordActivity(
      category: 'bisnis',
      action: 'hapus',
      title: 'Hapus catatan harga pembeli',
    );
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
    await _recordActivity(
      category: 'kelompok',
      action: existingId == null ? 'tambah' : 'ubah',
      title: '${existingId == null ? 'Tambah' : 'Edit'} anggota: ${member.memberName}',
      detail: 'Luas $areaHa ha • Varietas $variety',
    );
    await refreshAll();
  }

  Future<void> deleteGroupMember(String id) async {
    await _db.softDeleteGroupMember(id);
    await _recordActivity(
      category: 'kelompok',
      action: 'hapus',
      title: 'Hapus anggota kelompok tani',
    );
    await refreshAll();
  }

  // ---------------- CLOUD SYNC & BACKUP RESTORE ----------------

  Future<void> saveCloudConfig({
    required String url,
    required String anonKey,
    bool? allowCellularPhotos,
  }) async {
    await _db.setSetting('supabase_url', url.trim());
    await _db.setSetting('supabase_anon_key', anonKey.trim());
    if (allowCellularPhotos != null) {
      await _db.setSetting(
        'sync_allow_cellular_photos',
        allowCellularPhotos ? '1' : '0',
      );
    }
    await refreshAll();
  }

  Future<void> savePplContact({
    required String name,
    required String phone,
  }) async {
    await _db.setSetting('ppl_name', name.trim());
    await _db.setSetting('ppl_phone', phone.trim());
    await refreshAll();
  }

  Future<void> setDatasetTargetPerClass(int target) async {
    final safe = target.clamp(5, 1000);
    await _db.setSetting('dataset_target_per_class', safe.toString());
    await refreshAll();
  }

  Future<void> setHidePhotoGuide(bool hide) async {
    await _db.setSetting('hide_photo_guide', hide ? '1' : '0');
    await refreshAll();
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _db.setSetting('notifications_enabled', enabled ? '1' : '0');
    notificationsEnabled = enabled;
    await refreshAll();
    await _syncNotifications();
  }

  Future<void> markTourSeen({bool seen = true}) async {
    await _db.setSetting('tour_seen_v16', seen ? '1' : '0');
    hasSeenTour = seen;
    notifyListeners();
  }

  Future<void> saveReportPrefs(Map<String, dynamic> prefs) async {
    final raw = jsonEncode(prefs);
    await _db.setSetting('report_prefs_json', raw);
    reportPrefsJson = raw;
    notifyListeners();
  }

  /// Menyimpan baris hasil impor secara atomik dan mencatat undo impor terakhir.
  Future<int> commitAtomicImport({
    required String table,
    required String label,
    required List<Map<String, dynamic>> rows,
  }) async {
    final inserted = await _db.importRowsAtomic(table, rows);
    final ids = rows
        .map((r) => (r['id'] as String?) ?? '')
        .where((id) => id.isNotEmpty)
        .toList();
    final undoMeta = {
      'table': table,
      'label': label,
      'ids': ids,
      'count': inserted,
      'timestamp': DateTime.now().toIso8601String(),
    };
    await _db.setSetting('last_import_undo', jsonEncode(undoMeta));
    await _recordActivity(
      category: 'sistem',
      action: 'tambah',
      title: 'Impor $label: $inserted baris',
    );
    await refreshAll();
    return inserted;
  }

  /// Menyimpan impor multi-tabel (mis. Petak + Siklus + Jadwal otomatis) secara atomik.
  Future<int> commitMultiTableImport({
    required String label,
    required Map<String, List<Map<String, dynamic>>> tableRows,
  }) async {
    final inserted = await _db.importMultiTableAtomic(tableRows);
    final idsByTable = <String, List<String>>{};
    for (final entry in tableRows.entries) {
      final ids = entry.value
          .map((r) => (r['id'] as String?) ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      if (ids.isNotEmpty) idsByTable[entry.key] = ids;
    }
    final undoMeta = {
      'multi_table': true,
      'ids_by_table': idsByTable,
      'label': label,
      'count': inserted,
      'timestamp': DateTime.now().toIso8601String(),
    };
    await _db.setSetting('last_import_undo', jsonEncode(undoMeta));
    await _recordActivity(
      category: 'sistem',
      action: 'tambah',
      title: 'Impor $label: $inserted entri',
    );
    await refreshAll();
    await _syncNotifications();
    return inserted;
  }

  Future<int> undoLastImport() async {
    final undo = lastImportUndo;
    if (undo == null) return 0;
    final label = (undo['label'] as String?) ?? 'Data';
    int removed = 0;
    if (undo['multi_table'] == true && undo['ids_by_table'] is Map) {
      final raw = Map<String, dynamic>.from(undo['ids_by_table'] as Map);
      final parsed = <String, List<String>>{};
      for (final kv in raw.entries) {
        parsed[kv.key] = List<String>.from((kv.value as List?) ?? const []);
      }
      removed = await _db.deleteMultiTableRows(parsed);
    } else {
      final table = (undo['table'] as String?) ?? '';
      final ids = List<String>.from((undo['ids'] as List?) ?? const []);
      if (table.isEmpty || ids.isEmpty) return 0;
      removed = await _db.deleteRowsByIds(table, ids);
    }
    await _db.setSetting('last_import_undo', '');
    await _recordActivity(
      category: 'sistem',
      action: 'hapus',
      title: 'Batalkan impor terakhir ($label: $removed baris)',
    );
    await refreshAll();
    await _syncNotifications();
    return removed;
  }

  Future<void> recordLastBackupNow() async {
    await _db.setSetting('last_backup_at', DateTime.now().toUtc().toIso8601String());
    await refreshAll();
  }

  /// Menghapus seluruh data uji (transaksi, inventaris, bibit, bedengan, aktivitas, hama & foto)
  /// sambil mempertahankan data profil petani dan akun login.
  Future<void> clearTestData() async {
    await _db.clearTestData();
    await BackupService.clearTestPhotoFolders();
    await _recordActivity(
      category: 'sistem',
      action: 'hapus',
      title: 'Hapus data uji (profil & akun dipertahankan)',
    );
    await refreshAll();
  }

  Future<CloudSyncResult> syncToCloudNow() async {
    final result = await CloudSyncService.syncWithSupabase(
      supabaseUrl: supabaseUrl,
      anonKey: supabaseAnonKey,
      allowCellularPhotos: syncAllowCellularPhotos,
    );
    await _recordActivity(
      category: 'sistem',
      action: 'sync',
      title: result.success
          ? 'Sinkronisasi Supabase berhasil'
          : 'Sinkronisasi Supabase gagal',
      detail: result.message,
    );
    await refreshAll();
    return result;
  }

  Future<String> exportBackupJson() => _db.exportAllDataAsJson();

  Future<({String filename, Uint8List bytes})> createFullZipBackup() async {
    final dataMap = await _db.exportAllDataMap();
    final zipBytes = await ZipBackupService.buildZipBackupBytes(dataMap);
    final filename = ZipBackupService.buildBackupFileName();
    await ZipBackupService.saveLocalZipBackup(
      filename: filename,
      bytes: zipBytes,
    );
    await recordLastBackupNow();
    await _recordActivity(
      category: 'sistem',
      action: 'ekspor',
      title: 'Cadangkan Data Lengkap (.zip)',
      detail: filename,
    );
    await refreshAll();
    return (filename: filename, bytes: zipBytes);
  }

  Future<int> restoreFromZipSummary(
    BackupInspectionSummary summary, {
    required bool overwrite,
  }) async {
    final resolvedMap = await ZipBackupService.materializeBackupPhotos(summary);
    final count = await _db.importAllDataMap(
      resolvedMap,
      overwrite: overwrite,
    );
    await _recordActivity(
      category: 'sistem',
      action: 'ubah',
      title:
          'Pulihkan cadangan ZIP (${overwrite ? 'Timpa' : 'Gabungkan'} - $count data, ${summary.photoCount} foto)',
    );
    await refreshAll();
    await _syncNotifications();
    return count;
  }

  Future<int> restoreBackupJson(
    String jsonContent, {
    bool overwrite = false,
  }) async {
    final count = await _db.importAllDataFromJson(
      jsonContent,
      overwrite: overwrite,
    );
    await _recordActivity(
      category: 'sistem',
      action: 'ubah',
      title:
          'Restore backup (${overwrite ? 'Timpa' : 'Gabungkan'} • $count data)',
    );
    await refreshAll();
    await _syncNotifications();
    return count;
  }
}
