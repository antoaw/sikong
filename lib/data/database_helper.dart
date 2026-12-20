import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/schedule_service.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'sikong_v1.db';
  static const _dbVersion = AppConfig.dbSchemaVersion;
  static const _uuid = Uuid();

  static const syncableTables = [
    'farmers',
    'plots',
    'planting_cycles',
    'beds',
    'schedule_tasks',
    'transactions',
    'pest_logs',
    'inventory_items',
    'seed_stocks',
    'buyer_prices',
    'group_members',
    'activity_logs',
  ];

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final docsDir = await getApplicationDocumentsDirectory();
      final appDbDir = Directory(p.join(docsDir.path, 'UbiTrack'));
      if (!await appDbDir.exists()) {
        await appDbDir.create(recursive: true);
      }
      final fullPath = p.join(appDbDir.path, _dbName);
      return databaseFactoryFfi.openDatabase(
        fullPath,
        options: OpenDatabaseOptions(
          version: _dbVersion,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    }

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
        deleted_at TEXT,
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
        completed_at TEXT,
        notes TEXT,
        is_done INTEGER DEFAULT 0,
        status TEXT DEFAULT 'pending',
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
        buyer_name TEXT DEFAULT '',
        tx_date TEXT NOT NULL,
        note TEXT,
        photos_json TEXT,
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
        photos_json TEXT,
        ai_label TEXT,
        manual_label TEXT DEFAULT '',
        plant_part TEXT DEFAULT '',
        plant_age_days INTEGER DEFAULT 0,
        weather TEXT DEFAULT '',
        symptom_age_days INTEGER DEFAULT 0,
        action_taken TEXT,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await _createV2Tables(db);
    await _createV3Tables(db);
    await _createV4Tables(db);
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
        photos_json TEXT,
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

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS buyer_prices (
        id TEXT PRIMARY KEY,
        buyer_name TEXT NOT NULL,
        product_type TEXT DEFAULT 'Umbi Mentah',
        price_per_kg REAL NOT NULL,
        location TEXT,
        whatsapp_phone TEXT,
        recorded_at TEXT NOT NULL,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_members (
        id TEXT PRIMARY KEY,
        member_name TEXT NOT NULL,
        area_ha REAL NOT NULL,
        variety TEXT DEFAULT 'Lokal',
        planting_date TEXT NOT NULL,
        estimated_harvest_ton REAL DEFAULT 0,
        whatsapp_phone TEXT,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }

  Future<void> _createV4Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS beds (
        id TEXT PRIMARY KEY,
        cycle_id TEXT NOT NULL,
        bed_name TEXT NOT NULL,
        plant_count INTEGER NOT NULL,
        seed_variety TEXT DEFAULT 'Lokal',
        fertilizer_type TEXT DEFAULT 'Pupuk Kompos / Kandang',
        fertilizer_detail TEXT,
        treatment_cost_idr REAL DEFAULT 0,
        planted_date TEXT NOT NULL,
        harvested_plants INTEGER DEFAULT 0,
        harvest_kg REAL DEFAULT 0,
        harvest_price_per_kg REAL DEFAULT 1800,
        quality_note TEXT,
        photo_path TEXT,
        photos_json TEXT,
        note TEXT,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status TEXT DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS activity_logs (
        id TEXT PRIMARY KEY,
        timestamp TEXT NOT NULL,
        category TEXT DEFAULT 'sistem',
        action TEXT DEFAULT 'catatan',
        title TEXT NOT NULL,
        detail TEXT,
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
    if (oldVersion < 3) {
      await _createV3Tables(db);
    }
    if (oldVersion < 4) {
      await _createV4Tables(db);
    }
    if (oldVersion < 5) {
      await _migrateToV5(db);
    }
    if (oldVersion < 6) {
      await _migrateToV6(db);
    }
    if (oldVersion < 7) {
      await _migrateToV7(db);
    }
  }

  Future<void> _migrateToV7(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(schedule_tasks)');
    final colNames = cols.map((c) => c['name'] as String).toSet();
    if (!colNames.contains('status')) {
      await db.execute(
        "ALTER TABLE schedule_tasks ADD COLUMN status TEXT DEFAULT 'pending'",
      );
      await db.execute(
        "UPDATE schedule_tasks SET status = 'done' WHERE is_done = 1",
      );
    }
  }

  /// Helper migrasi publik agar dapat diuji langsung pada unit test migrasi v1.4.0 -> v1.5.0.
  Future<void> runUpgradeForTest(Database db, int oldVersion, int newVersion) =>
      _onUpgrade(db, oldVersion, newVersion);

  Future<void> _migrateToV5(Database db) async {
    const tablesNeedingPhotos = [
      'transactions',
      'pest_logs',
      'inventory_items',
      'beds',
    ];
    for (final table in tablesNeedingPhotos) {
      final cols = await db.rawQuery('PRAGMA table_info($table)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('photos_json')) {
        await db.execute('ALTER TABLE $table ADD COLUMN photos_json TEXT');
      }
    }
  }

  Future<void> _migrateToV6(Database db) async {
    Future<void> addColumnIfMissing(
      String table,
      String column,
      String definition,
    ) async {
      final cols = await db.rawQuery('PRAGMA table_info($table)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains(column)) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
      }
    }

    await addColumnIfMissing('farmers', 'deleted_at', 'TEXT');
    await addColumnIfMissing('schedule_tasks', 'completed_at', 'TEXT');
    await addColumnIfMissing('transactions', 'buyer_name', "TEXT DEFAULT ''");
    await addColumnIfMissing('pest_logs', 'manual_label', "TEXT DEFAULT ''");
    await addColumnIfMissing('pest_logs', 'plant_part', "TEXT DEFAULT ''");
    await addColumnIfMissing('pest_logs', 'plant_age_days', 'INTEGER DEFAULT 0');
    await addColumnIfMissing('pest_logs', 'weather', "TEXT DEFAULT ''");
    await addColumnIfMissing(
      'pest_logs',
      'symptom_age_days',
      'INTEGER DEFAULT 0',
    );

    // Bersihkan teks "(cek PPL)" dari nama varietas siklus lama agar bersih di laporan
    final cycles = await db.query('planting_cycles', columns: ['id', 'variety']);
    for (final row in cycles) {
      final rawVariety = (row['variety'] as String?) ?? '';
      final cleaned = AppConfig.cleanVarietyName(rawVariety);
      if (cleaned != rawVariety) {
        await db.update(
          'planting_cycles',
          {'variety': cleaned},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }

    // Migrasi data hama lama: kosongkan ai_label yang terisi otomatis tanpa model TFLite;
    // salin ke manual_label hanya jika petani memilih kategori manual secara langsung
    // (sehat / belum_pasti / pengamatan tanpa gejala otomatis).
    final pests = await db.query(
      'pest_logs',
      columns: ['id', 'ai_label', 'manual_label', 'symptom_ids', 'match_score'],
    );
    for (final row in pests) {
      final oldAi = ((row['ai_label'] as String?) ?? '').trim();
      final existingManual = ((row['manual_label'] as String?) ?? '').trim();
      final rawSymptoms = ((row['symptom_ids'] as String?) ?? '').trim();
      final score = (row['match_score'] as num?)?.toInt() ?? 0;
      final hadNoAutoMatch =
          score == 0 || rawSymptoms.isEmpty || rawSymptoms == '[]';
      final isExplicitManual =
          oldAi == 'sehat' || oldAi == 'belum_pasti' || hadNoAutoMatch;

      final nextManual = existingManual.isNotEmpty
          ? existingManual
          : (isExplicitManual && oldAi.isNotEmpty ? oldAi : '');

      await db.update(
        'pest_logs',
        {
          'ai_label': '',
          'manual_label': nextManual,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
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
      variety: 'Singkong Manis / Lokal',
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

  // ---------------- SETTINGS (CLOUD CONFIG) ----------------

  Future<String> getSetting(String key, {String fallback = ''}) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return fallback;
    return (rows.first['value'] as String?) ?? fallback;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- FARMER ----------------

  Future<FarmerProfile> getFarmerProfile() async {
    final db = await database;
    final rows = await db.query('farmers', limit: 1);
    if (rows.isEmpty) {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final fallback = FarmerProfile(
        id: _uuid.v4(),
        name: 'Petani UbiTrack',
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

  Future<void> upsertTransaction(FarmTransaction tx) async {
    final db = await database;
    final updated = tx.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'transactions',
      updated.toMap(),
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

  // ---------------- PEST LOGS ----------------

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

  // ---------------- BUYER PRICES ----------------

  Future<List<BuyerPrice>> getBuyerPrices() async {
    final db = await database;
    final rows = await db.query(
      'buyer_prices',
      where: 'deleted_at IS NULL',
      orderBy: 'price_per_kg DESC',
    );
    return rows.map(BuyerPrice.fromMap).toList();
  }

  Future<void> upsertBuyerPrice(BuyerPrice item) async {
    final db = await database;
    final updated = item.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'buyer_prices',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteBuyerPrice(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'buyer_prices',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- GROUP MEMBERS ----------------

  Future<List<GroupMember>> getGroupMembers() async {
    final db = await database;
    final rows = await db.query(
      'group_members',
      where: 'deleted_at IS NULL',
      orderBy: 'member_name ASC',
    );
    return rows.map(GroupMember.fromMap).toList();
  }

  Future<void> upsertGroupMember(GroupMember member) async {
    final db = await database;
    final updated = member.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'group_members',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteGroupMember(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'group_members',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- PLANTING BEDS (BEDENGAN UJI COBA) ----------------

  Future<List<PlantingBed>> getBeds({String? cycleId}) async {
    final db = await database;
    final rows = await db.query(
      'beds',
      where: cycleId == null
          ? 'deleted_at IS NULL'
          : 'cycle_id = ? AND deleted_at IS NULL',
      whereArgs: cycleId == null ? null : [cycleId],
      orderBy: 'planted_date ASC, bed_name ASC',
    );
    return rows.map(PlantingBed.fromMap).toList();
  }

  Future<void> upsertBed(PlantingBed bed) async {
    final db = await database;
    final updated = bed.copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      syncStatus: 'pending',
    );
    await db.insert(
      'beds',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteBed(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'beds',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- ACTIVITY LOGS (RIWAYAT AKTIVITAS) ----------------

  Future<List<ActivityLogEntry>> getActivityLogs({int limit = 300}) async {
    final db = await database;
    final rows = await db.query(
      'activity_logs',
      where: 'deleted_at IS NULL',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map(ActivityLogEntry.fromMap).toList();
  }

  Future<void> insertActivityLog(ActivityLogEntry entry) async {
    final db = await database;
    await db.insert(
      'activity_logs',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> softDeleteActivityLog(String id) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'activity_logs',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---------------- SYNC HELPERS (SUPABASE V2) ----------------

  Future<List<Map<String, dynamic>>> getPendingRows(String table) async {
    final db = await database;
    return db.query(table, where: "sync_status != 'synced'");
  }

  Future<void> markRowsSynced(String table, List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        table,
        {'sync_status': 'synced'},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> countPendingSyncRecords() async {
    final db = await database;
    var total = 0;
    for (final table in syncableTables) {
      final res = await db.rawQuery(
        "SELECT COUNT(*) as c FROM $table WHERE sync_status != 'synced'",
      );
      total += (res.first['c'] as num?)?.toInt() ?? 0;
    }
    return total;
  }

  Future<void> markRowsConflict(String table, List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        table,
        {'sync_status': 'conflict'},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<Map<String, dynamic>?> getRowById(String table, String id) async {
    final db = await database;
    final rows = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> upsertRawRow(String table, Map<String, dynamic> row) async {
    final db = await database;
    final colsInfo = await db.rawQuery('PRAGMA table_info($table)');
    final allowedCols = colsInfo.map((c) => c['name'] as String).toSet();
    final filtered = <String, dynamic>{};
    for (final kv in row.entries) {
      if (allowedCols.contains(kv.key)) {
        filtered[kv.key] = kv.value;
      }
    }
    if (filtered.isEmpty) return;
    await db.insert(
      table,
      filtered,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> countRecordsUpdatedSince(String? isoTimestamp) async {
    final db = await database;
    var total = 0;
    const trackedTables = [
      'plots',
      'planting_cycles',
      'beds',
      'schedule_tasks',
      'transactions',
      'pest_logs',
      'inventory_items',
      'seed_stocks',
      'buyer_prices',
      'group_members',
      'activity_logs',
    ];
    for (final table in trackedTables) {
      final res = (isoTimestamp == null || isoTimestamp.isEmpty)
          ? await db.rawQuery(
              'SELECT COUNT(*) as c FROM $table WHERE deleted_at IS NULL',
            )
          : await db.rawQuery(
              'SELECT COUNT(*) as c FROM $table WHERE updated_at > ? AND deleted_at IS NULL',
              [isoTimestamp],
            );
      total += (res.first['c'] as num?)?.toInt() ?? 0;
    }
    return total;
  }

  /// Menyimpan daftar baris hasil impor dalam 1 transaksi atomik (semua sukses atau batal semua).
  Future<int> importRowsAtomic(
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return 0;
    final db = await database;
    var inserted = 0;
    await db.transaction((txn) async {
      final colsInfo = await txn.rawQuery('PRAGMA table_info($table)');
      final allowedCols = colsInfo.map((c) => c['name'] as String).toSet();
      for (final row in rows) {
        final filtered = <String, dynamic>{};
        for (final kv in row.entries) {
          if (allowedCols.contains(kv.key)) {
            filtered[kv.key] = kv.value;
          }
        }
        if (filtered.isEmpty) continue;
        await txn.insert(
          table,
          filtered,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        inserted++;
      }
    });
    return inserted;
  }

  /// Menyimpan banyak tabel sekaligus dalam 1 transaksi atomik (mis. impor Petak + Siklus + Jadwal).
  Future<int> importMultiTableAtomic(
    Map<String, List<Map<String, dynamic>>> tableRows,
  ) async {
    if (tableRows.isEmpty) return 0;
    final db = await database;
    var inserted = 0;
    await db.transaction((txn) async {
      for (final entry in tableRows.entries) {
        final table = entry.key;
        final rows = entry.value;
        if (rows.isEmpty) continue;
        final colsInfo = await txn.rawQuery('PRAGMA table_info($table)');
        final allowedCols = colsInfo.map((c) => c['name'] as String).toSet();
        for (final row in rows) {
          final filtered = <String, dynamic>{};
          for (final kv in row.entries) {
            if (allowedCols.contains(kv.key)) {
              filtered[kv.key] = kv.value;
            }
          }
          if (filtered.isEmpty) continue;
          await txn.insert(
            table,
            filtered,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          inserted++;
        }
      }
    });
    return inserted;
  }

  /// Membatalkan hasil impor terakhir secara atomik berdasarkan daftar ID.
  Future<int> deleteRowsByIds(String table, List<String> ids) async {
    if (ids.isEmpty) return 0;
    final db = await database;
    var removed = 0;
    await db.transaction((txn) async {
      for (final id in ids) {
        removed += await txn.delete(table, where: 'id = ?', whereArgs: [id]);
      }
    });
    return removed;
  }

  Future<int> deleteMultiTableRows(Map<String, List<String>> idsByTable) async {
    if (idsByTable.isEmpty) return 0;
    final db = await database;
    var removed = 0;
    await db.transaction((txn) async {
      for (final entry in idsByTable.entries) {
        for (final id in entry.value) {
          removed += await txn.delete(
            entry.key,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }
    });
    return removed;
  }

  /// Menghapus semua data uji (transaksi, inventaris, bibit, bedengan, aktivitas, hama)
  /// tanpa menghapus profil petani, akun login, atau konfigurasi dasar.
  Future<void> clearTestData() async {
    final db = await database;
    const tablesToClear = [
      'transactions',
      'inventory_items',
      'seed_stocks',
      'beds',
      'activity_logs',
      'pest_logs',
    ];
    await db.transaction((txn) async {
      for (final table in tablesToClear) {
        await txn.delete(table);
      }
    });
  }

  // ---------------- BACKUP & RESTORE JSON / ZIP ----------------

  Future<Map<String, dynamic>> exportAllDataMap() async {
    final db = await database;
    final payload = <String, dynamic>{
      'app': AppConfig.appName,
      'app_version': AppConfig.appVersion,
      'schema_version': _dbVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
    };
    for (final table in syncableTables) {
      if (table == 'farmers') {
        payload[table] = await db.query(table);
      } else {
        payload[table] = await db.query(table, where: 'deleted_at IS NULL');
      }
    }
    return payload;
  }

  Future<String> exportAllDataAsJson() async {
    final payload = await exportAllDataMap();
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Memulihkan data dari Map hasil Backup UbiTrack (juga mendukung backup SiKong lama).
  /// Jika [overwrite] true, tabel non-pengaturan dibersihkan terlebih dahulu sebelum diisi ulang.
  Future<int> importAllDataMap(
    Map<String, dynamic> decoded, {
    bool overwrite = false,
  }) async {
    final appTag = decoded['app'];
    if (appTag != 'UbiTrack' && appTag != 'SiKong') {
      throw const FormatException(
        'Format file bukan backup UbiTrack yang valid.',
      );
    }

    final db = await database;
    var restoredRows = 0;

    await db.transaction((txn) async {
      if (overwrite) {
        for (final table in syncableTables) {
          if (decoded[table] is List) {
            await txn.delete(table);
          }
        }
      }
      for (final table in syncableTables) {
        final rawList = decoded[table];
        if (rawList is! List) continue;
        final colsInfo = await txn.rawQuery('PRAGMA table_info($table)');
        final allowedCols = colsInfo.map((c) => c['name'] as String).toSet();

        for (final entry in rawList) {
          if (entry is! Map) continue;
          final filtered = <String, dynamic>{};
          for (final kv in entry.entries) {
            final colName = kv.key.toString();
            if (allowedCols.contains(colName)) {
              filtered[colName] = kv.value;
            }
          }
          if (filtered.isNotEmpty) {
            await txn.insert(
              table,
              filtered,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            restoredRows++;
          }
        }
      }
    });

    return restoredRows;
  }

  /// Memulihkan semua data dari string JSON hasil Backup UbiTrack / SiKong.
  /// Mengembalikan jumlah total baris yang berhasil dipulihkan.
  Future<int> importAllDataFromJson(
    String jsonContent, {
    bool overwrite = false,
  }) async {
    final decoded = jsonDecode(jsonContent);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Format file bukan backup UbiTrack yang valid.',
      );
    }
    return importAllDataMap(decoded, overwrite: overwrite);
  }
}
