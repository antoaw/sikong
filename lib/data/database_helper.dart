import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/schedule_service.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'sikong_v1.db';
  static const _dbVersion = 2;
  static const _uuid = Uuid();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    return openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE farmers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        farmer_group TEXT,
        village TEXT,
        timezone TEXT DEFAULT 'Asia/Makassar',
        photo_path TEXT,
        total_land_ha REAL DEFAULT 0.5,
        username TEXT DEFAULT 'anto',
        password_hash TEXT DEFAULT '',
        require_login INTEGER DEFAULT 0,
        updated_at TEXT NOT NULL,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE plots (
        id TEXT PRIMARY KEY,
        farmer_id TEXT NOT NULL,
        name TEXT NOT NULL,
        area_ha REAL NOT NULL,
        soil_type TEXT,
        soil_ph REAL,
        location_note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE planting_cycles (
        id TEXT PRIMARY KEY,
        plot_id TEXT NOT NULL,
        name TEXT NOT NULL,
        variety TEXT,
        spacing_row_cm INTEGER DEFAULT 100,
        spacing_col_cm INTEGER DEFAULT 80,
        planting_date TEXT NOT NULL,
        target_usage TEXT,
        status TEXT DEFAULT 'aktif',
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE schedule_tasks (
        id TEXT PRIMARY KEY,
        cycle_id TEXT NOT NULL,
        title TEXT NOT NULL,
        category TEXT,
        due_date TEXT NOT NULL,
        notes TEXT,
        is_done INTEGER DEFAULT 0,
        notify_enabled INTEGER DEFAULT 1,
        notification_id INTEGER NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        cycle_id TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        amount_idr REAL NOT NULL,
        weight_kg REAL DEFAULT 0,
        sales_channel TEXT,
        tx_date TEXT NOT NULL,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE pest_logs (
        id TEXT PRIMARY KEY,
        cycle_id TEXT NOT NULL,
        observed_at TEXT NOT NULL,
        symptom_ids TEXT,
        suspected_pest TEXT,
        match_score INTEGER DEFAULT 0,
        photo_path TEXT,
        ai_label TEXT,
        action_taken TEXT,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await _createV2Tables(db);
    await _seedInitialData(db);
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        price_idr REAL NOT NULL,
        quantity INTEGER NOT NULL,
        condition TEXT DEFAULT 'Baik',
        note TEXT,
        photo_path TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS seed_stocks (
        id TEXT PRIMARY KEY,
        seed_type TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        origin TEXT,
        price_idr REAL NOT NULL,
        condition TEXT DEFAULT 'Baik',
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final cols = await db.rawQuery('PRAGMA table_info(farmers)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('photo_path')) {
        await db.execute('ALTER TABLE farmers ADD COLUMN photo_path TEXT');
      }
      if (!colNames.contains('total_land_ha')) {
        await db.execute(
          'ALTER TABLE farmers ADD COLUMN total_land_ha REAL DEFAULT 0.5',
        );
      }
      if (!colNames.contains('username')) {
        await db.execute(
          "ALTER TABLE farmers ADD COLUMN username TEXT DEFAULT 'anto'",
        );
      }
      if (!colNames.contains('password_hash')) {
        await db.execute(
          "ALTER TABLE farmers ADD COLUMN password_hash TEXT DEFAULT ''",
        );
      }
      if (!colNames.contains('require_login')) {
        await db.execute(
          'ALTER TABLE farmers ADD COLUMN require_login INTEGER DEFAULT 0',
        );
      }
      await _createV2Tables(db);
    }
  }

  Future<void> _seedInitialData(Database db) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final farmerId = _uuid.v4();
    final plotId = _uuid.v4();
    final cycleId = _uuid.v4();

    final farmer = FarmerProfile(
      id: farmerId,
      name: 'Anto',
      farmerGroup: 'Kelompok Tani Dilang Puti',
      village: 'Dilang Puti, Kec. Bentian Besar, Kutai Barat',
      timezone: 'Asia/Makassar',
      totalLandHa: 0.5,
      username: 'anto',
      updatedAt: nowIso,
    );
    await db.insert('farmers', farmer.toMap());

    final plot = Plot(
      id: plotId,
      farmerId: farmerId,
      name: 'Kebun Utama 0,5 Ha',
      areaHa: 0.5,
      soilType: 'Bekas gusuran, kekuningan/kemerahan (dugaan Ultisol)',
      soilPh: 5.0,
      locationNote: 'Kampung Dilang Puti',
      updatedAt: nowIso,
    );
    await db.insert('plots', plot.toMap());

    final plantingDate = DateTime.now().add(const Duration(days: 14));
    final cycle = PlantingCycle(
      id: cycleId,
      plotId: plotId,
      name: 'Musim Tanam 1 (${plantingDate.year})',
      variety: 'Singkong Manis / Lokal (cek PPL)',
      spacingRowCm: 100,
      spacingColCm: 80,
      plantingDate:
          DateTime(plantingDate.year, plantingDate.month, plantingDate.day),
      targetUsage: 'Pakan ternak, keripik & jual mentah',
      status: 'aktif',
      updatedAt: nowIso,
    );
    await db.insert('planting_cycles', cycle.toMap());

    final tasks = ScheduleService.generateForCycle(
      cycle: cycle,
      areaHa: plot.areaHa,
    );
    for (final task in tasks) {
      await db.insert('schedule_tasks', task.toMap());
    }
  }

  // ---------------- FARMER ----------------

  Future<FarmerProfile> getFarmerProfile() async {
    final db = await database;
    final rows = await db.query('farmers', limit: 1);
    if (rows.isEmpty) {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final fallback = FarmerProfile(
        id: _uuid.v4(),
        name: 'Petani SiKong',
        farmerGroup: 'Kelompok Tani',
        village: '',
        timezone: 'Asia/Makassar',
        updatedAt: nowIso,
      );
      await db.insert('farmers', fallback.toMap());
      return fallback;
    }
    return FarmerProfile.fromMap(rows.first);
  }

  Future<void> saveFarmerProfile(FarmerProfile profile) async {
    final db = await database;
    final updated = profile.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'farmers',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- PLOTS ----------------

  Future<List<Plot>> getPlots() async {
    final db = await database;
    final rows = await db.query(
      'plots',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(Plot.fromMap).toList();
  }

  Future<void> upsertPlot(Plot plot) async {
    final db = await database;
    final updated = plot.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'plots',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeletePlot(String plotId) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'plots',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [plotId],
    );
    final cycles = await db.query(
      'planting_cycles',
      columns: ['id'],
      where: 'plot_id = ? AND deleted_at IS NULL',
      whereArgs: [plotId],
    );
    for (final row in cycles) {
      await softDeleteCycle(row['id'] as String);
    }
  }

  // ---------------- PLANTING CYCLES ----------------

  Future<List<PlantingCycle>> getCycles({String? plotId}) async {
    final db = await database;
    final rows = await db.query(
      'planting_cycles',
      where: plotId == null
          ? 'deleted_at IS NULL'
          : 'plot_id = ? AND deleted_at IS NULL',
      whereArgs: plotId == null ? null : [plotId],
      orderBy: 'planting_date DESC',
    );
    return rows.map(PlantingCycle.fromMap).toList();
  }

  Future<void> createCycleWithSchedule({
    required PlantingCycle cycle,
    required double areaHa,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'planting_cycles',
        cycle.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final tasks = ScheduleService.generateForCycle(
        cycle: cycle,
        areaHa: areaHa,
      );
      for (final task in tasks) {
        await txn.insert('schedule_tasks', task.toMap());
      }
    });
  }

  Future<void> updateCycle(PlantingCycle cycle) async {
    final db = await database;
    final updated = cycle.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.update(
      'planting_cycles',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [cycle.id],
    );
  }

  Future<void> regenerateScheduleForCycle({
    required PlantingCycle cycle,
    required double areaHa,
  }) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'schedule_tasks',
        {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
        where: 'cycle_id = ? AND deleted_at IS NULL',
        whereArgs: [cycle.id],
      );
      final tasks = ScheduleService.generateForCycle(
        cycle: cycle,
        areaHa: areaHa,
      );
      for (final task in tasks) {
        await txn.insert('schedule_tasks', task.toMap());
      }
    });
  }

  Future<void> softDeleteCycle(String cycleId) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'planting_cycles',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [cycleId],
    );
    await db.update(
      'schedule_tasks',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'cycle_id = ? AND deleted_at IS NULL',
      whereArgs: [cycleId],
    );
  }

  // ---------------- SCHEDULE TASKS ----------------

  Future<List<ScheduleTask>> getTasks({String? cycleId}) async {
    final db = await database;
    final rows = await db.query(
      'schedule_tasks',
      where: cycleId == null
          ? 'deleted_at IS NULL'
          : 'cycle_id = ? AND deleted_at IS NULL',
      whereArgs: cycleId == null ? null : [cycleId],
      orderBy: 'due_date ASC',
    );
    return rows.map(ScheduleTask.fromMap).toList();
  }

  Future<void> upsertTask(ScheduleTask task) async {
    final db = await database;
    final updated = task.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'schedule_tasks',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteTask(String taskId) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'schedule_tasks',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [taskId],
    );
  }

  // ---------------- TRANSACTIONS ----------------

  Future<List<FarmTransaction>> getTransactions({String? cycleId}) async {
    final db = await database;
    final rows = await db.query(
      'transactions',
      where: cycleId == null
          ? 'deleted_at IS NULL'
          : 'cycle_id = ? AND deleted_at IS NULL',
      whereArgs: cycleId == null ? null : [cycleId],
      orderBy: 'tx_date DESC',
    );
    return rows.map(FarmTransaction.fromMap).toList();
  }

  Future<void> insertTransaction(FarmTransaction tx) async {
    final db = await database;
    await db.insert(
      'transactions',
      tx.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteTransaction(String txId) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'transactions',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [txId],
    );
  }

  // ---------------- PEST LOGS (AI DATASET) ----------------

  Future<List<PestLog>> getPestLogs({String? cycleId}) async {
    final db = await database;
    final rows = await db.query(
      'pest_logs',
      where: cycleId == null
          ? 'deleted_at IS NULL'
          : 'cycle_id = ? AND deleted_at IS NULL',
      whereArgs: cycleId == null ? null : [cycleId],
      orderBy: 'observed_at DESC',
    );
    return rows.map(PestLog.fromMap).toList();
  }

  Future<void> insertPestLog(PestLog log) async {
    final db = await database;
    await db.insert(
      'pest_logs',
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeletePestLog(String logId) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'pest_logs',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [logId],
    );
  }

  // ---------------- INVENTORY ITEMS ----------------

  Future<List<InventoryItem>> getInventoryItems() async {
    final db = await database;
    final rows = await db.query(
      'inventory_items',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(InventoryItem.fromMap).toList();
  }

  Future<void> upsertInventoryItem(InventoryItem item) async {
    final db = await database;
    final updated = item.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'inventory_items',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteInventoryItem(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'inventory_items',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- SEED STOCKS ----------------

  Future<List<SeedStock>> getSeedStocks() async {
    final db = await database;
    final rows = await db.query(
      'seed_stocks',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(SeedStock.fromMap).toList();
  }

  Future<void> upsertSeedStock(SeedStock stock) async {
    final db = await database;
    final updated = stock.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'seed_stocks',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteSeedStock(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'seed_stocks',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- BACKUP JSON ----------------

  Future<String> exportAllDataAsJson() async {
    final db = await database;
    final payload = {
      'app': 'SiKong',
      'schema_version': _dbVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'farmers': await db.query('farmers'),
      'plots': await db.query('plots', where: 'deleted_at IS NULL'),
      'planting_cycles':
          await db.query('planting_cycles', where: 'deleted_at IS NULL'),
      'schedule_tasks':
          await db.query('schedule_tasks', where: 'deleted_at IS NULL'),
      'transactions':
          await db.query('transactions', where: 'deleted_at IS NULL'),
      'pest_logs': await db.query('pest_logs', where: 'deleted_at IS NULL'),
      'inventory_items':
          await db.query('inventory_items', where: 'deleted_at IS NULL'),
      'seed_stocks':
          await db.query('seed_stocks', where: 'deleted_at IS NULL'),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
